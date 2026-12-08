// The app's real search against the local Supabase: it finds people and posts by any part of their text, and leaves
// out what the server hides.
@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/feed/feed_repository.dart';
import 'package:procap/features/search/search_repository.dart';

import 'test_people.dart';

void main() {
  test('search finds people and posts by any part of their text, but not removed posts', () async {
    final word = 'Qzx${DateTime.now().microsecondsSinceEpoch % 100000}';
    final asha = await signUp('Asha$word');
    final ravi = await signUp('Ravi');
    final feed = FeedRepository(asha.client);
    await feed.createPost(userId: asha.id, body: 'Plots near $word Road');
    await feed.createPost(userId: asha.id, body: 'Removed $word post');
    final removed = await admin.from('posts').select('id').eq('author_id', asha.id).like('body', 'Removed%').single();
    await admin.from('posts').update({'hidden_at': DateTime.now().toUtc().toIso8601String(), 'hidden_reason': 'removed'}).eq('id', removed['id'] as String);

    final hits = await SearchRepository(ravi.client).search(word.toLowerCase());
    expect([for (final hit in hits) if (hit.kind == SearchKind.person) hit.id], [asha.id]);
    expect([for (final hit in hits) if (hit.kind == SearchKind.post) hit.title], ['Plots near $word Road']);
    expect(await SearchRepository(ravi.client).search('qz'), isEmpty, reason: 'fewer than 3 letters');
  });
}
