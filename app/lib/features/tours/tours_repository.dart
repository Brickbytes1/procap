import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/paged_list.dart';
import '../../core/time_cursor.dart';

/// How many tours the Tours tab loads at a time: a few videos ahead, without fetching links nobody swipes to.
const toursPageSize = 5;

/// A short vertical video of a property, and who posted it.
class Tour {
  const Tour({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorPhotoPath,
    this.caption,
    this.locality,
    required this.videoUrl,
    this.posterUrl,
    required this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final String? caption;
  final String? locality;
  final String videoUrl;

  /// The video's first frame, shown while the video loads; null for a tour without one.
  final String? posterUrl;
  final DateTime createdAt;
}

final toursRepositoryProvider = Provider<ToursRepository>((ref) => ToursRepository(Supabase.instance.client));

/// Reads property tours. Who can see which tour is decided by the database; nobody adds one from the app yet.
class ToursRepository {
  ToursRepository(this._client);

  final SupabaseClient _client;

  /// The next [toursPageSize] tours after [after] (or the first page), newest first.
  Future<List<Tour>> fetchPage({Tour? after}) async {
    final publicUrl = _client.storage.from('tours').getPublicUrl;
    final rows = await _client
        .from('tours')
        .select(
          'id, caption, locality, video_path, poster_path, created_at, author:profiles!tours_author_id_fkey!inner(id, full_name, avatar_path)',
        )
        .pageByTime(afterTime: after?.createdAt, afterId: after?.id, limit: toursPageSize);
    return [
      for (final row in rows)
        if (row['author'] case final Map<String, dynamic> author)
          Tour(
            id: row['id'] as String,
            authorId: author['id'] as String,
            authorName: author['full_name'] as String,
            authorPhotoPath: author['avatar_path'] as String?,
            caption: row['caption'] as String?,
            locality: row['locality'] as String?,
            videoUrl: publicUrl(row['video_path'] as String),
            posterUrl: switch (row['poster_path']) {
              final String path => publicUrl(path),
              _ => null,
            },
            createdAt: DateTime.parse(row['created_at'] as String),
          ),
    ];
  }
}

/// The Tours tab's videos, newest first, a page at a time.
final toursProvider = AsyncNotifierProvider.autoDispose<ToursController, PagedList<Tour>>(ToursController.new);

class ToursController extends PagedListController<Tour> {
  @override
  int get pageSize => toursPageSize;

  @override
  Future<List<Tour>> fetchPage(Tour? after) => ref.read(toursRepositoryProvider).fetchPage(after: after);
}
