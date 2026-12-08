import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'app_tab.dart';
import 'procap_top_bar.dart';
import 'theme/app_theme.dart';

/// Stands in for a tab whose screens are not built yet: Tours, as property videos need the video service.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.tab});

  final AppTab tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const ProcapTopBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.x6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tab.icon,
                size: 56,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: Spacing.x3),
              Text(tab.label(l10n), style: theme.textTheme.headlineSmall),
              const SizedBox(height: Spacing.x2),
              Text(
                tab == AppTab.tours ? l10n.toursSoon : l10n.comingSoon,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
