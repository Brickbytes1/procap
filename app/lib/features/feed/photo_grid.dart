import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/friendly_error_message.dart';
import '../../core/paged_list.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/load_more_footer.dart';
import '../../l10n/app_localizations.dart';
import '../profile/city.dart';
import 'feed_repository.dart';
import 'photo_feed_controller.dart';
import 'post.dart';
import 'post_viewer_screen.dart';

/// Posts with photos as a three-column grid, for a scroll view: a profile's Posts tab as masonry, Explore with [bento]
/// as a bento grid of big and small tiles. Tapping a tile opens them full screen, in the same order, to scroll through.
/// [emptyText] shows when there are none.
List<Widget> photoGridSlivers(BuildContext context, WidgetRef ref, PostGrid grid, {required String emptyText, bool bento = false}) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  return switch (ref.watch(photoFeedProvider(grid))) {
    AsyncValue(:final value?) => _grid(ref, grid, value, emptyText, theme, bento: bento),
    AsyncValue(:final error?) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.x6),
            child: Column(
              children: [
                Text(friendlyErrorMessage(error, l10n), style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                TextButton(onPressed: () => ref.invalidate(photoFeedProvider(grid)), child: Text(l10n.tryAgain)),
              ],
            ),
          ),
        ),
      ],
    _ => [if (bento) _bentoGrid(9, (index) => const _SkeletonTile()) else _skeletonGrid()],
  };
}

List<Widget> _grid(WidgetRef ref, PostGrid grid, PagedList<Post> page, String emptyText, ThemeData theme, {required bool bento}) => [
      if (page.items.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.x6),
            child: Text(emptyText, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
          ),
        ),
      if (bento)
        _bentoGrid(page.items.length, (index) => _PhotoTile(post: page.items[index], grid: grid))
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
          sliver: SliverToBoxAdapter(
            child: _Masonry(
              ratios: [for (final post in page.items) tileRatio(post.photos.first)],
              tile: (index) => _PhotoTile(post: page.items[index], grid: grid),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: LoadMoreFooter(
          hasMore: page.hasMore,
          error: page.loadMoreError,
          onLoadMore: ref.read(photoFeedProvider(grid).notifier).loadMore,
        ),
      ),
    ];

Widget _skeletonGrid() => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
      sliver: SliverToBoxAdapter(
        child: Builder(
          builder: (context) => _Masonry(
            ratios: const [5 / 4, 9 / 16, 5 / 4, 5 / 4, 4 / 5, 5 / 4, 9 / 16, 5 / 4, 5 / 4],
            tile: (index) => DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(_tileRadius),
              ),
            ),
          ),
        ),
      ),
    );

/// Explore's bento grid, built three tiles at a time: a big tile with two small ones beside it, then a row of three,
/// then the big tile on the other side, and so on. Lazy, so only the tiles on screen load their photos.
Widget _bentoGrid(int count, Widget Function(int index) tile) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
      sliver: SliverList.builder(
        itemCount: (count / 3).ceil(),
        itemBuilder: (context, block) => Padding(
          padding: const EdgeInsets.only(bottom: _gap),
          child: _BentoBlock(
            layout: _BentoLayout.values[block % _BentoLayout.values.length],
            tiles: [for (var index = block * 3; index < count && index < block * 3 + 3; index++) tile(index)],
          ),
        ),
      ),
    );

enum _BentoLayout { bigLeft, row, bigRight, tallRow }

/// Up to three tiles in one of the bento layouts.
class _BentoBlock extends StatelessWidget {
  const _BentoBlock({required this.layout, required this.tiles});

  final _BentoLayout layout;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final cell = (constraints.maxWidth - 2 * _gap) / 3;
          final big = 2 * cell + _gap;
          Widget at(int index, double width, double height) =>
              SizedBox(width: width, height: height, child: index < tiles.length ? tiles[index] : null);
          return switch (layout) {
            _BentoLayout.row || _BentoLayout.tallRow => Row(
                spacing: _gap,
                children: [for (var index = 0; index < 3; index++) at(index, cell, layout == _BentoLayout.row ? cell : cell * 1.4)],
              ),
            _BentoLayout.bigLeft || _BentoLayout.bigRight => Row(
                spacing: _gap,
                textDirection: layout == _BentoLayout.bigLeft ? TextDirection.ltr : TextDirection.rtl,
                children: [
                  at(0, big, big),
                  Column(spacing: _gap, children: [at(1, cell, cell), at(2, cell, cell)]),
                ],
              ),
          };
        },
      );
}

/// A tile-shaped placeholder while the photos load.
class _SkeletonTile extends StatelessWidget {
  const _SkeletonTile();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(_tileRadius)),
      );
}

const _tileRadius = 19.0;
const _gap = 11.0;

/// A tile's width over its height: the photo's own shape, kept between the design's wide 5:4 and tall 9:16 tiles.
double tileRatio(PostPhoto photo) => (photo.width / photo.height).clamp(9 / 16, 5 / 4);

/// Three columns of tiles of different heights, the design's photo grid: each tile goes under the shortest column.
class _Masonry extends StatelessWidget {
  const _Masonry({required this.ratios, required this.tile});

  final List<double> ratios;
  final Widget Function(int index) tile;

  @override
  Widget build(BuildContext context) {
    final columns = [<int>[], <int>[], <int>[]];
    final heights = [0.0, 0.0, 0.0];
    for (var index = 0; index < ratios.length; index++) {
      final shortest = heights.indexOf(heights.reduce((a, b) => a < b ? a : b));
      columns[shortest].add(index);
      heights[shortest] += 1 / ratios[index];
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _gap,
      children: [
        for (final column in columns)
          Expanded(
            child: Column(
              spacing: _gap,
              children: [for (final index in column) AspectRatio(aspectRatio: ratios[index], child: tile(index))],
            ),
          ),
      ],
    );
  }
}

/// One photo post: the photo, a save button at the top left, and where and by whom at the bottom.
class _PhotoTile extends ConsumerWidget {
  const _PhotoTile({required this.post, required this.grid});

  final Post post;
  final PostGrid grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final place = post.locality ?? cityLabel(post.city, l10n);
    return Semantics(
      button: true,
      label: post.body ?? post.authorName,
      child: GestureDetector(
        onTap: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (context) => PostViewerScreen(initialPostId: post.id, grid: grid),
          ),
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(_tileRadius),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: Image.network(
                  post.photos.first.previewUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => Icon(Icons.broken_image_outlined, color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.55, 1],
                    colors: [Colors.transparent, Color(0x8C000000)],
                  ),
                ),
              ),
              Positioned(
                left: 4,
                top: 4,
                child: IconButton(
                  tooltip: post.savedByMe ? l10n.unsavePost : l10n.savePost,
                  onPressed: () => ref.read(photoFeedProvider(grid).notifier).toggleSave(post).catchError((Object error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
                    }
                  }),
                  icon: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: post.savedByMe ? 0.6 : 0.45), shape: BoxShape.circle),
                    child: Icon(post.savedByMe ? Icons.bookmark : Icons.bookmark_border, size: 17, color: Colors.white),
                  ),
                ),
              ),
              if (post.photos.length > 1)
                const Positioned(
                  top: Spacing.x3,
                  right: Spacing.x3,
                  child: Icon(Icons.collections, size: 18, color: Colors.white, shadows: [Shadow(blurRadius: 4)]),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 9,
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (place != null)
                        Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w700)),
                      Text(
                        post.authorName.split(' ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
