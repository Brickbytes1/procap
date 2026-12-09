import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/paged_list.dart';
import '../../core/procap_top_bar.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_photo.dart';
import 'tour_video.dart';
import 'tours_repository.dart';

/// The Tours tab: property videos, one per screen, swiped up for the next, like Instagram reels.
class ToursScreen extends ConsumerWidget {
  const ToursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tours = ref.watch(toursProvider);
    return Scaffold(
      appBar: const ProcapTopBar(),
      body: switch (tours) {
        AsyncValue(:final value?) when value.items.isEmpty => _Message(text: l10n.toursEmpty),
        AsyncValue(:final value?) => _TourPages(list: value),
        AsyncValue(:final error?) => _Message(
            text: friendlyErrorMessage(error, l10n),
            onRetry: () => ref.invalidate(toursProvider),
          ),
        _ => const ColoredBox(color: Colors.black, child: SizedBox.expand()),
      },
    );
  }
}

class _TourPages extends ConsumerWidget {
  const _TourPages({required this.list});

  final PagedList<Tour> list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tours = list.items;
    final controller = ref.read(toursProvider.notifier);
    return ColoredBox(
      color: Colors.black,
      child: PageView.builder(
        scrollDirection: Axis.vertical,
        // One more page while more can load: it loads them, or offers Try again when that failed.
        itemCount: tours.length + (list.hasMore ? 1 : 0),
        onPageChanged: (index) {
          if (index >= tours.length - 2) controller.loadMore();
        },
        itemBuilder: (context, index) {
          // Keyed by tour, so after a refresh a page never keeps the player of the tour that was there before.
          if (index < tours.length) return _TourPage(key: ValueKey(tours[index].id), tour: tours[index]);
          final error = list.loadMoreError;
          return error == null
              ? const SizedBox.expand()
              : _Message(text: friendlyErrorMessage(error, l10n), onRetry: controller.loadMore, onVideo: true);
        },
      ),
    );
  }
}

/// One tour: the video with its author, place and caption over the bottom, above the floating menu.
class _TourPage extends ConsumerWidget {
  const _TourPage({super.key, required this.tour});

  final Tour tour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const onVideo = TextStyle(color: Colors.white, shadows: [Shadow(blurRadius: 4)]);
    final caption = tour.caption;
    final locality = tour.locality;
    return Stack(
      fit: StackFit.expand,
      children: [
        ref.watch(tourVideoProvider)(tour.videoUrl),
        Align(
          alignment: Alignment.bottomCenter,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
            child: Padding(
              // Clear of the floating menu, as the feed is.
              padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x8, Spacing.x4, 120),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(Radii.element),
                    onTap: () => context.push('/people/${tour.authorId}'),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PersonSquare(name: tour.authorName, photoPath: tour.authorPhotoPath, size: 36, ring: Colors.white),
                          const SizedBox(width: Spacing.x2),
                          Flexible(
                            child: Text(
                              tour.authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: onVideo.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (locality != null)
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 18, color: Colors.white),
                        const SizedBox(width: Spacing.x1),
                        Flexible(child: Text(locality, style: onVideo, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  if (caption != null) ...[
                    const SizedBox(height: Spacing.x1),
                    Text(caption, style: onVideo, maxLines: 3, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A short line in the middle of the tab (nothing to show, or what went wrong), with Try again when it can help.
class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry, this.onVideo = false});

  final String text;
  final VoidCallback? onRetry;

  /// Drawn on the black video area rather than the page.
  final bool onVideo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final retry = onRetry;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.x6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: onVideo ? const TextStyle(color: Colors.white) : Theme.of(context).textTheme.bodyLarge,
            ),
            if (retry != null) ...[
              const SizedBox(height: Spacing.x4),
              FilledButton(onPressed: retry, child: Text(l10n.tryAgain)),
            ],
          ],
        ),
      ),
    );
  }
}
