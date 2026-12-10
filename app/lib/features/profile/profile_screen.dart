import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_tab.dart';
import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../feed/edit_post_sheet.dart';
import '../feed/feed_repository.dart';
import '../feed/photo_feed_controller.dart';
import '../feed/photo_grid.dart';
import '../feed/post_card.dart';
import '../levels/level_strip.dart';
import '../levels/levels_repository.dart';
import '../network/network_providers.dart';
import '../network/team_controls.dart';
import '../network/team_section.dart';
import '../portfolio/portfolio_section.dart';
import '../sharing/share_card.dart';
import '../sharing/share_card_screen.dart';
import '../stories/stories_row.dart';
import 'profile.dart';
import 'profile_providers.dart';
import 'profile_view.dart';
import 'thought_deck.dart';

/// Your own profile, opened from the top bar, as the design: the credential card with your counts, Edit profile and
/// Settings, then folder tabs for your posts with photos, your thoughts (text posts), your achievements (portfolio)
/// and your team. Share and Saved sit in the bar; the round photo on the card adds to your story. [openTeam] opens
/// the Team tab, from a team invite notification.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.openTeam = false});

  final bool openTeam;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Posts, Thoughts, Achievements or Team.
  late int _tab = widget.openTeam ? _teamTab : 0;

  static const _teamTab = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider);
    final shareCode = profile.value?.shareCode;
    return Scaffold(
      appBar: AppBar(
        title: Semantics(
          label: l10n.tabProfile,
          excludeSemantics: true,
          child: Text(
            l10n.appName.toUpperCase(),
            style: TextStyle(fontFamily: 'Audiowide', fontSize: 28, letterSpacing: 0.9, color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
        // Opened from the top bar, so Back returns there; after a jump straight here, Back goes to the Feed.
        leading: context.canPop() ? null : BackButton(onPressed: () => context.go(AppTab.home.path)),
        actions: [
          // The sharing loop starts here: a card for WhatsApp Status with the person's invite link.
          if (profile.value case final me? when shareCode != null)
            IconButton(
              tooltip: l10n.shareMyProfile,
              icon: const Icon(Icons.ios_share_outlined),
              onPressed: () => showShareCard(context, ShareCard.profile(name: me.fullName, photoPath: me.photoPath, shareCode: shareCode)),
            ),
          IconButton(tooltip: l10n.saved, icon: const Icon(Icons.bookmark_border), onPressed: () => context.push('/profile/saved')),
        ],
      ),
      body: switch (profile) {
        AsyncData(value: final me?) => _body(context, me),
        AsyncError(:final error) => ListView(
            padding: const EdgeInsets.all(Spacing.x6),
            children: [
              Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
              TextButton(onPressed: () => ref.invalidate(myProfileProvider), child: Text(l10n.tryAgain)),
            ],
          ),
        AsyncData() => Center(child: Text(l10n.profileNotFound)),
        _ => ListView(padding: const EdgeInsets.all(Spacing.x4), children: const [ProfileViewSkeleton()]),
      },
    );
  }

  Widget _body(BuildContext context, Profile me) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final photos = (authorId: me.id, photos: true);
    final thoughts = (authorId: me.id, photos: false);
    final outlined = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: theme.colorScheme.onSurface,
      side: BorderSide(color: theme.colorScheme.onSurface, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      textStyle: theme.textTheme.labelLarge,
    );
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(photoFeedProvider(photos));
        ref.invalidate(photoFeedProvider(thoughts));
        ref.invalidate(myProfileFiguresProvider);
        ref.invalidate(myLevelProvider);
        ref.invalidate(followCountsProvider(me.id));
        if (_tab == _teamTab) refreshTeams(ref);
        return ref.refresh(myProfileProvider.future);
      },
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x2, Spacing.x4, 0),
            sliver: SliverList.list(
              children: [
                ProfileView(
                  profile: me,
                  follows: ref.watch(followCountsProvider(me.id)).value,
                  figures: ref.watch(myProfileFiguresProvider).value,
                  ring: (label: l10n.profileAddStory, onTap: () => addToStory(context, ref)),
                ),
                const SizedBox(height: Spacing.x3),
                const LevelStrip(),
                const SizedBox(height: Spacing.x3),
                Row(
                  spacing: Spacing.x2,
                  children: [
                    Expanded(
                      child: OutlinedButton(style: outlined, onPressed: () => context.push('/profile/edit'), child: Text(l10n.editProfile)),
                    ),
                    OutlinedButton.icon(
                      style: outlined.copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 48))),
                      onPressed: () => context.push('/profile/settings'),
                      icon: const Icon(Icons.settings_outlined, size: 21),
                      label: Text(l10n.settingsHeading),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.x4),
                _FolderTabs(
                  labels: [l10n.profilePosts, l10n.profileThoughts, l10n.profileAchievements, l10n.profileTeam],
                  selected: _tab,
                  onSelect: (index) => setState(() => _tab = index),
                ),
              ],
            ),
          ),
          DecoratedSliver(
            // The card colour, as the cards; its posts and thoughts scroll inside it.
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: Spacing.x4)),
                ...switch (_tab) {
                  0 => photoGridSlivers(context, ref, photos, emptyText: l10n.profilePostsEmpty),
                  1 => _thoughtSlivers(context, thoughts),
                  _teamTab => [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
                        sliver: SliverToBoxAdapter(child: TeamSection(profile: me, isMine: true)),
                      ),
                    ],
                  _ => [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: Spacing.x4),
                        sliver: SliverToBoxAdapter(child: PortfolioSection(userId: me.id, isMine: true)),
                      ),
                    ],
                },
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _thoughtSlivers(BuildContext context, PostGrid thoughts) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return switch (ref.watch(photoFeedProvider(thoughts))) {
      AsyncValue(:final value?) when value.items.isEmpty => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Text(l10n.profileThoughtsEmpty, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            ),
          ),
        ],
      AsyncValue(:final value?) => [
          SliverToBoxAdapter(
            child: ThoughtDeck(
              thoughts: value,
              onLoadMore: ref.read(photoFeedProvider(thoughts).notifier).loadMore,
              onEdit: (post) async {
                final saved = await showEditPostSheet(context, post);
                if (saved != null && context.mounted) ref.read(photoFeedProvider(thoughts).notifier).postEdited(saved);
              },
            ),
          ),
        ],
      AsyncValue(:final error?) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.x6),
              child: Column(
                children: [
                  Text(friendlyErrorMessage(error, l10n), textAlign: TextAlign.center),
                  TextButton(onPressed: () => ref.invalidate(photoFeedProvider(thoughts)), child: Text(l10n.tryAgain)),
                ],
              ),
            ),
          ),
        ],
      _ => [const SliverToBoxAdapter(child: PostCardSkeleton())],
    };
  }
}

/// The design's folder tabs: the chosen one is card-coloured and joins the panel under it.
class _FolderTabs extends StatelessWidget {
  const _FolderTabs({required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: Spacing.x1,
      children: [
        for (var index = 0; index < labels.length; index++)
          Expanded(
            child: Semantics(
              selected: index == selected,
              button: true,
              child: Transform.translate(
                offset: Offset(0, index == selected ? 1 : 0),
                child: Material(
                  // The open folder takes the card colour, joined to the panel under it; the others are clear.
                  color: index == selected ? theme.cardTheme.color : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                  child: InkWell(
                    onTap: () => onSelect(index),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: Spacing.x1),
                      child: Text(
                        labels[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: index == selected ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
