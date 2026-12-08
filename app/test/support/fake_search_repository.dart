import 'package:procap/features/search/search_repository.dart';

/// Search in memory, for tests: every query finds [hits]; set [error] to make it fail. [queries] records what was
/// asked of the server.
class FakeSearchRepository implements SearchRepository {
  FakeSearchRepository({this.hits = const []});

  List<SearchHit> hits;
  Object? error;
  final List<String> queries = [];

  @override
  Future<List<SearchHit>> search(String query) async {
    queries.add(query);
    if (error case final error?) throw error;
    return hits;
  }
}
