import 'package:procap/features/nearby/nearby_repository.dart';

/// Nearby postings in memory, for tests: filters by radius and kind like nearby_posts(), nearest first.
class FakeNearbyRepository implements NearbyRepository {
  FakeNearbyRepository({List<NearbyPost>? postings}) : postings = postings ?? [];

  final List<NearbyPost> postings;
  final List<int> radiiAsked = [];

  @override
  Future<List<NearbyPost>> nearby({
    required double lat,
    required double lng,
    required int radiusKm,
    ListingKind? kind,
    NearbyPost? after,
  }) async {
    radiiAsked.add(radiusKm);
    if (after != null) return const [];
    return [
      for (final posting in postings)
        if (posting.distanceMetres <= radiusKm * 1000 && (kind == null || posting.kind == kind)) posting,
    ]..sort((a, b) => a.distanceMetres.compareTo(b.distanceMetres));
  }
}
