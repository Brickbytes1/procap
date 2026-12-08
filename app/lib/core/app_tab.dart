import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// The four tabs of the floating bottom menu, with the Create button between Explore and Tours. Chat and Profile
/// open from the top bar instead (the Procap design).
enum AppTab {
  home('/home', Icons.notes, Icons.notes),
  explore('/explore', Icons.explore_outlined, Icons.explore_outlined),
  tours('/tours', Icons.smart_display_outlined, Icons.smart_display_outlined),
  games('/play', Icons.sports_esports_outlined, Icons.sports_esports_outlined);

  const AppTab(this.path, this.icon, this.selectedIcon);

  final String path;
  final IconData icon;
  final IconData selectedIcon;

  String label(AppLocalizations l10n) => switch (this) {
    AppTab.home => l10n.tabFeed,
    AppTab.explore => l10n.tabExplore,
    AppTab.tours => l10n.tabTours,
    AppTab.games => l10n.tabGames,
  };
}
