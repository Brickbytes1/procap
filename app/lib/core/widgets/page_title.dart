import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The design's big page heading with a short line under it, such as "Messages" and "7 unread".
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.x6 - 2, Spacing.x1, Spacing.x6 - 2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(fontSize: 32, height: 1.05, fontWeight: FontWeight.w800, letterSpacing: -0.6),
            ),
          ),
          if (subtitle case final subtitle?) ...[
            const SizedBox(height: Spacing.x1 + 1),
            Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14, color: theme.colorScheme.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}
