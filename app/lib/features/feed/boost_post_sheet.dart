import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../levels/level_lock.dart';
import '../profile/city.dart';
import '../profile/profile_providers.dart';
import 'boosts_repository.dart';
import 'my_boosts_screen.dart';
import 'post.dart';

const boostDayChoices = [3, 7, 14];
const boostBudgetChoices = [10000, 50000, 100000];

/// What one view costs, as the database sets it for a new boost; the sheet shows the views a budget buys.
const boostViewPricePaise = 10;

/// "Boost post" from the post's ⋯ menu: below Gold, the lock sheet says what unlocks it; at Gold, a few big choices
/// and one button. The boost runs once a moderator approves it.
Future<void> boostOwnPost(BuildContext context, WidgetRef ref, String postId) async {
  if (!await checkLevel(context, ref, needed: boostOwnPostsLevel) || !context.mounted) return;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _BoostPostSheet(postId: postId),
  );
  if (sent != true || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  ref.invalidate(myBoostsProvider);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(l10n.boostSent),
      action: SnackBarAction(label: l10n.myBoosts, onPressed: () => context.push('/profile/boosts')),
      persist: false,
    ));
}

/// "Boost post" right under the person's own post, as Instagram has it, so nobody hunts for it in a menu. Nothing
/// for someone else's post, a company post (boosted from the web dashboard) or a post already shown as an ad.
class BoostPostButton extends ConsumerWidget {
  const BoostPostButton({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = post.authorId == ref.watch(authServiceProvider).currentUserId;
    if (!mine || post.companyId != null || post.boostId != null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.x2),
      child: FilledButton.tonalIcon(
        onPressed: () => boostOwnPost(context, ref, post.id),
        icon: const Icon(Icons.campaign_outlined),
        label: Text(AppLocalizations.of(context).boostPost),
      ),
    );
  }
}

class _BoostPostSheet extends ConsumerStatefulWidget {
  const _BoostPostSheet({required this.postId});

  final String postId;

  @override
  ConsumerState<_BoostPostSheet> createState() => _BoostPostSheetState();
}

class _BoostPostSheetState extends ConsumerState<_BoostPostSheet> {
  bool _myCityOnly = true;
  int _days = boostDayChoices[1];
  int _budgetPaise = boostBudgetChoices[1];
  bool _sending = false;
  String? _error;

  Future<void> _send(String? myCity) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(boostsRepositoryProvider).boostPost(
            widget.postId,
            cities: [if (_myCityOnly && myCity != null) myCity],
            days: _days,
            budgetPaise: _budgetPaise,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = friendlyErrorMessage(error, AppLocalizations.of(context)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final city = ref.watch(myProfileProvider).value?.city;
    // "My city" only for a city ProCap knows; otherwise the boost goes to every city.
    final myCity = city == null || city == City.other ? null : city;
    final rupees = NumberFormat.simpleCurrency(locale: 'en_IN', name: 'INR', decimalDigits: 0);
    final views = NumberFormat.decimalPattern('en_IN').format(_budgetPaise ~/ boostViewPricePaise);

    Widget choices<T>(String label, List<T> values, T selected, String Function(T) name, void Function(T) pick) =>
        Padding(
          padding: const EdgeInsets.only(bottom: Spacing.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.titleSmall),
              const SizedBox(height: Spacing.x2),
              Wrap(
                spacing: Spacing.x2,
                runSpacing: Spacing.x2,
                children: [
                  for (final value in values)
                    ChoiceChip(label: Text(name(value)), selected: value == selected, onSelected: (_) => setState(() => pick(value))),
                ],
              ),
            ],
          ),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Spacing.x6, 0, Spacing.x6, Spacing.x6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.boostPost, style: text.titleLarge),
            const SizedBox(height: Spacing.x4),
            if (myCity != null)
              choices<bool>(l10n.boostWhoSees, const [true, false], _myCityOnly,
                  (mine) => mine ? myCity.label(l10n) : l10n.boostAllCities, (mine) => _myCityOnly = mine),
            choices<int>(l10n.boostHowLong, boostDayChoices, _days, l10n.boostDays, (days) => _days = days),
            choices<int>(l10n.boostBudget, boostBudgetChoices, _budgetPaise, (paise) => rupees.format(paise / 100),
                (paise) => _budgetPaise = paise),
            Text(l10n.boostAboutViews(views), style: text.bodyMedium),
            const SizedBox(height: Spacing.x1),
            Text(l10n.boostReviewNote, style: text.bodySmall),
            if (_error case final error?) ...[
              const SizedBox(height: Spacing.x3),
              Text(error, style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: Spacing.x4),
            FilledButton.icon(
              onPressed: _sending ? null : () => _send(myCity?.name),
              icon: const Icon(Icons.campaign_outlined),
              label: Text(l10n.boostSend),
            ),
          ],
        ),
      ),
    );
  }
}
