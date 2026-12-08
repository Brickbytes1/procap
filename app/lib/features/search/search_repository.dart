import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final searchRepositoryProvider = Provider<SearchRepository>((ref) => SearchRepository(Supabase.instance.client));

/// What the search box finds for [query], grouped by kind. Empty below [searchMinLength] characters.
final searchResultsProvider = FutureProvider.autoDispose.family<List<SearchHit>, String>(
  (ref, query) => query.trim().length < searchMinLength ? Future.value(const []) : ref.read(searchRepositoryProvider).search(query.trim()),
);

/// The server matches from this many characters up.
const searchMinLength = 3;

/// The kinds of thing search finds, in the order the results list them.
enum SearchKind { person, company, community, hashtag, question, post }

/// One thing found: a person, company, community, hashtag, question or post.
class SearchHit {
  const SearchHit({required this.kind, required this.id, required this.title, this.detail, this.city, this.amount, this.photoPath});

  factory SearchHit.fromRow(Map<String, dynamic> row) => SearchHit(
        kind: SearchKind.values.byName(row['kind'] as String),
        id: row['id'] as String,
        title: row['title'] as String,
        detail: row['detail'] as String?,
        city: row['city'] as String?,
        amount: row['amount'] as int?,
        photoPath: row['photo_path'] as String?,
      );

  final SearchKind kind;

  /// The thing's id; for a hashtag, the tag itself.
  final String id;

  /// A name, a question's title or a post's text.
  final String title;

  /// A person's headline or company, or a question's topic.
  final String? detail;

  /// A city code.
  final String? city;

  /// Followers of a company, members of a community, answers to a question, likes on a post.
  final int? amount;
  final String? photoPath;
}

/// Searches everything a signed-in person may see, through one server function (the five best of each kind).
class SearchRepository {
  SearchRepository(this._client);

  final SupabaseClient _client;

  Future<List<SearchHit>> search(String query) async {
    final rows = await _client.rpc<List<dynamic>>('search_everything', params: {'query': query});
    return [for (final row in rows) SearchHit.fromRow(row as Map<String, dynamic>)];
  }
}
