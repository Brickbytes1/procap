import 'dart:async';

import 'package:procap/features/tours/tours_repository.dart';

/// Property tours in memory, for tests: pages of [toursPageSize], newest first as given; [failing] makes every fetch
/// fail, and [pagesAsked] records each page's cursor (null for the first page).
class FakeToursRepository implements ToursRepository {
  FakeToursRepository({List<Tour>? tours}) : tours = tours ?? [];

  final List<Tour> tours;
  final List<String?> pagesAsked = [];
  bool failing = false;

  /// While set and not completed, pages wait: the screen shows its loading state.
  Completer<void>? hold;

  @override
  Future<List<Tour>> fetchPage({Tour? after}) async {
    pagesAsked.add(after?.id);
    await hold?.future;
    if (failing) throw Exception('offline');
    final start = after == null ? 0 : tours.indexWhere((tour) => tour.id == after.id) + 1;
    return tours.skip(start).take(toursPageSize).toList();
  }
}

/// A tour by [author] at [locality], posted [minutesAgo] minutes ago.
Tour sampleTour(
  String id, {
  String author = 'Meera Iyer',
  String? locality = 'Vaishali Nagar',
  String? caption,
  String? posterUrl,
  int minutesAgo = 10,
}) => Tour(
  id: id,
  authorId: 'author-$id',
  authorName: author,
  caption: caption,
  locality: locality,
  videoUrl: 'https://videos.test/$id.mp4',
  posterUrl: posterUrl,
  createdAt: DateTime.now().subtract(Duration(minutes: minutesAgo)),
);
