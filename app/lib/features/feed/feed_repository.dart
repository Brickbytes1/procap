import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/photo_compress.dart';
import 'post.dart';
import '../../core/time_cursor.dart';
import '../../core/ignore_duplicate.dart';

/// How many posts the feed loads at a time (architecture: 10 items per load).
const feedPageSize = 10;

/// Most photos one post can have (same limit as the database).
const maxPhotosPerPost = 10;

/// Longer side of a full photo; the picker shrinks photos to this before anything else.
const fullPhotoSize = 1600.0;

/// Which posts a photo grid or list of thoughts shows: with photos or text only, from everyone or one author.
typedef PostGrid = ({String? authorId, bool photos});

/// The Feed's grid: everyone's posts with photos.
const everyonesPhotos = (authorId: null, photos: true);

final feedRepositoryProvider = Provider<FeedRepository>((ref) => FeedRepository(Supabase.instance.client));

/// Reads the feed and writes posts. Who can see and write what is decided by the database (row-level security).
class FeedRepository {
  FeedRepository(this._client);

  final SupabaseClient _client;
  final _random = Random.secure();

  /// The next [feedPageSize] posts after [after] (or the first page, without it): the ranked Home feed, or with a
  /// [tag], that hashtag's posts newest first.
  Future<List<Post>> fetchPage({Post? after, String? tag}) async {
    final photoUrl = _client.storage.from('post-photos').getPublicUrl;
    if (tag == null) return _markFollowed(await _rankedPage(after, photoUrl));
    // Read from the tag's index (newest first) rather than scanning every post for the tag.
    final query = _client.from('post_hashtags').select('post:posts!inner(${Post.columns})').eq('tag', tag);
    final rows = await query.pageByTime(
      afterTime: after?.createdAt,
      afterId: after?.id,
      limit: feedPageSize,
      timeColumn: 'post_created_at',
      idColumn: 'post_id',
    );
    return [for (final row in rows) Post.fromRow(row['post'] as Map<String, dynamic>, photoUrl: photoUrl)];
  }

  /// [posts] with the "Following" chip on those whose author the reader follows: one query for the page's authors.
  Future<List<Post>> _markFollowed(List<Post> posts) async {
    final myId = _client.auth.currentUser?.id;
    if (posts.isEmpty || myId == null) return posts;
    final rows = await _client
        .from('follows')
        .select('followee_id')
        .eq('follower_id', myId)
        .inFilter('followee_id', {for (final post in posts) post.authorId}.toList());
    final followed = {for (final row in rows) row['followee_id'] as String};
    return [for (final post in posts) followed.contains(post.authorId) ? post.withFollowedByMe() : post];
  }

  /// The Home feed as ranked by the server (ranked_feed(): network, city, freshness, popularity; plain newest first
  /// for people who turned personalisation off), then those posts' details.
  Future<List<Post>> _rankedPage(Post? after, String Function(String path) photoUrl) async {
    final cursor = after?.feedCursor;
    final ranked = await _client.rpc<List<dynamic>>('ranked_feed', params: {
      if (cursor != null) 'as_of': cursor.scoredAsOf.toUtc().toIso8601String(),
      if (cursor != null) 'after_score': cursor.score,
      if (cursor != null) 'after_id': after?.id,
    });
    if (ranked.isEmpty) return const [];
    final cursors = <String, FeedCursor>{
      for (final row in ranked.cast<Map<String, dynamic>>())
        row['post_id'] as String: (score: (row['score'] as num).toDouble(), scoredAsOf: DateTime.parse(row['scored_as_of'] as String)),
    };
    final rows = await _client.from('posts').select(Post.columns).inFilter('id', cursors.keys.toList());
    final posts = {for (final row in rows) row['id'] as String: Post.fromRow(row, photoUrl: photoUrl)};
    return [
      for (final MapEntry(key: id, value: cursor) in cursors.entries)
        if (posts[id] case final post?) post.inRankedFeed(cursor),
    ];
  }

  /// The next [feedPageSize] posts of [grid] after [after], newest first: posts with photos (the Feed's grid, a
  /// profile's Posts tab) or text only (a profile's Thoughts tab), from everyone or one author. Its own query, so a
  /// feed of mostly text never makes the grid page through everything looking for photos.
  Future<List<Post>> fetchGridPage(PostGrid grid, {Post? after}) async {
    final photoUrl = _client.storage.from('post-photos').getPublicUrl;
    var query = _client.from('posts').select(Post.columns);
    query = grid.photos ? query.neq('photos', '[]') : query.eq('photos', '[]');
    if (grid.authorId case final authorId?) query = query.eq('author_id', authorId);
    final rows = await query.pageByTime(afterTime: after?.createdAt, afterId: after?.id, limit: feedPageSize);
    return [for (final row in rows) Post.fromRow(row, photoUrl: photoUrl)];
  }

  /// One post, for a post shared in a chat; null when the reader cannot see it (removed, or its author's account gone).
  Future<Post?> fetchPost(String postId) async {
    final row = await _client.from('posts').select(Post.columns).eq('id', postId).maybeSingle();
    return row == null ? null : Post.fromRow(row, photoUrl: _client.storage.from('post-photos').getPublicUrl);
  }

  /// The reader's saved posts, most recently saved first. People can read only their own saves.
  Future<List<Post>> fetchSavedPage({Post? after}) async {
    final photoUrl = _client.storage.from('post-photos').getPublicUrl;
    final rows = await _client
        .from('saved_posts')
        .select('created_at, post:posts!inner(${Post.columns})')
        .pageByTime(afterTime: after?.savedAt, afterId: after?.id, limit: feedPageSize, idColumn: 'post_id');
    return [
      for (final row in rows)
        Post.fromRow(row['post'] as Map<String, dynamic>, photoUrl: photoUrl).inSavedList(DateTime.parse(row['created_at'] as String)),
    ];
  }

  /// Saves the post for later. Saving it twice (a retry) is not an error.
  Future<void> save(String postId) async {
    await ignoreDuplicate(_client.from('saved_posts').insert({'post_id': postId}));
  }

  /// Takes the post off the reader's Saved screen. Row-level security limits the delete to their own save.
  Future<void> unsave(String postId) => _client.from('saved_posts').delete().eq('post_id', postId);

  /// Likes the post. Liking it twice (for example, a retry after a dropped connection) is not an error.
  Future<void> like(String postId) async {
    await ignoreDuplicate(_client.from('post_likes').insert({'post_id': postId}));
  }

  /// Takes back the reader's like. Row-level security limits the delete to their own like.
  Future<void> unlike(String postId) => _client.from('post_likes').delete().eq('post_id', postId);

  /// Changes the text of the reader's own post (null: a photo post without text) and returns it as saved, with the
  /// hashtags the server found in the new text. Null if it can no longer be edited (removed by moderators, or gone).
  Future<Post?> editPost(String postId, String? body) async {
    final updated = await _client.from('posts').update({'body': body}).eq('id', postId).select('id');
    if (updated.isEmpty) return null;
    return fetchPost(postId);
  }

  /// Uploads [photos] (already shrunk by the picker) into the person's folder, then saves the post.
  Future<void> createPost({required String userId, String? body, List<Uint8List> photos = const []}) async {
    final savedPhotos = await Future.wait([for (final photo in photos) _uploadPhoto(userId, photo)]);
    await _client.from('posts').insert({'body': body, 'photos': savedPhotos});
  }

  /// Saves a full JPEG and a small preview of [photo] and returns the post's entry for it.
  Future<Map<String, Object>> _uploadPhoto(String userId, Uint8List photo) async {
    // Re-encoding also removes the photo's hidden details (EXIF), such as where it was taken: the bucket is public.
    // The size limits act on the shorter side; the full photo is already small enough, so only the preview shrinks.
    final full = await compressPhoto(photo, maxSide: fullPhotoSize.toInt(), quality: 80);
    final preview = await compressPhoto(photo, maxSide: 540, quality: 70);
    final id = _newPhotoId();
    // A photo never changes once uploaded, so phones and the CDN may keep it for a year.
    const options = FileOptions(contentType: 'image/jpeg', cacheControl: '31536000');
    final bucket = _client.storage.from('post-photos');
    await Future.wait([
      bucket.uploadBinary('$userId/$id', full.bytes, fileOptions: options),
      bucket.uploadBinary('$userId/$id-preview', preview.bytes, fileOptions: options),
    ]);
    return {'id': id, 'width': preview.width, 'height': preview.height};
  }

  /// 32 random hex characters, the form the database expects for a photo id.
  String _newPhotoId() => [for (var i = 0; i < 16; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}
