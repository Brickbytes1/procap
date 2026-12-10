import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/undo_snack_bar.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../profile/profile_photo.dart';
import 'network_providers.dart';
import 'team_repository.dart';

/// Reloads every team list after a change, wherever it shows.
void refreshTeams(WidgetRef ref) {
  ref.invalidate(teamLeadersProvider);
  ref.invalidate(teamMembersProvider);
  ref.invalidate(teamInvitesProvider);
  ref.invalidate(teamLinkProvider);
  ref.invalidate(teamVisibilityProvider);
}

/// Makes a team change on the server, then reloads the team lists; a refusal shows as a friendly message.
Future<void> changeTeam(BuildContext context, WidgetRef ref, Future<void> Function(TeamRepository repository) change) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await change(ref.read(teamRepositoryProvider));
    refreshTeams(ref);
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
  }
}

/// One person in a team tree or an invite: photo, name and an optional note; tapping opens their profile.
class TeamRow extends StatelessWidget {
  const TeamRow({super.key, required this.person, this.note, this.trailing, this.highlighted = false});

  final TeamPerson person;
  final String? note;
  final Widget? trailing;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        selected: highlighted,
        leading: ProfileAvatar(photoPath: person.photoPath, radius: 20),
        title: Text(person.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: note == null ? null : Text(note!),
        trailing: trailing,
        onTap: highlighted ? null : () => context.push('/profile/people/${person.id}'),
      );
}

/// Who sees my team: Only me, Followers or Everyone.
class TeamVisibilityChoice extends ConsumerWidget {
  const TeamVisibilityChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(teamVisibilityProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.teamWhoSees, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: Spacing.x2),
        SegmentedButton<TeamVisibility>(
          showSelectedIcon: false,
          emptySelectionAllowed: true,
          segments: [
            ButtonSegment(value: TeamVisibility.onlyMe, icon: const Icon(Icons.lock_outline), label: Text(l10n.teamOnlyMe)),
            ButtonSegment(value: TeamVisibility.followers, icon: const Icon(Icons.people_outline), label: Text(l10n.teamFollowers)),
            ButtonSegment(value: TeamVisibility.everyone, icon: const Icon(Icons.public), label: Text(l10n.teamEveryone)),
          ],
          selected: {?current},
          onSelectionChanged:
              current == null ? null : (chosen) => changeTeam(context, ref, (repository) => repository.setVisibility(chosen.single)),
        ),
      ],
    );
  }
}

/// Leaders asking me into their team: Accept or Decline on each, like follow requests.
class TeamInvites extends ConsumerStatefulWidget {
  const TeamInvites({super.key});

  @override
  ConsumerState<TeamInvites> createState() => _TeamInvitesState();
}

class _TeamInvitesState extends ConsumerState<TeamInvites> {
  final Set<String> _declined = {};

  void _decline(TeamPerson leader, String me) {
    final repository = ref.read(teamRepositoryProvider);
    sendAfterUndo(
      context,
      AppLocalizations.of(context).teamInviteDeclined,
      onHide: () => setState(() => _declined.add(leader.id)),
      onRestore: () {
        if (mounted) setState(() => _declined.remove(leader.id));
      },
      send: () => repository.endLink(leaderId: leader.id, memberId: me),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invites = ref.watch(teamInvitesProvider).value;
    final me = ref.watch(authServiceProvider).currentUserId;
    final waiting = [...?invites?.items.where((leader) => !_declined.contains(leader.id))];
    if (waiting.isEmpty || me == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.teamInvitesHeading, style: Theme.of(context).textTheme.titleSmall),
        for (final leader in waiting) ...[
          TeamRow(person: leader, note: l10n.teamInviteFrom(leader.fullName)),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => changeTeam(context, ref, (repository) => repository.accept(leader.id)),
                  child: Text(l10n.acceptButton),
                ),
              ),
              const SizedBox(width: Spacing.x2),
              Expanded(child: OutlinedButton(onPressed: () => _decline(leader, me), child: Text(l10n.declineButton))),
            ],
          ),
          const SizedBox(height: Spacing.x3),
        ],
        if (invites?.hasMore ?? false)
          TextButton(onPressed: ref.read(teamInvitesProvider.notifier).loadMore, child: Text(l10n.showMore)),
        const SizedBox(height: Spacing.x3),
      ],
    );
  }
}

/// On someone else's profile: Add to team, or where things stand between you.
class TeamAction extends ConsumerWidget {
  const TeamAction({super.key, required this.personId});

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(authServiceProvider).currentUserId;
    final link = ref.watch(teamLinkProvider(personId)).value;
    if (me == null || link == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: switch (link) {
        TeamLink.none => OutlinedButton.icon(
            onPressed: () => changeTeam(context, ref, (repository) => repository.invite(personId)),
            icon: const Icon(Icons.group_add_outlined),
            label: Text(l10n.teamAdd),
          ),
        // Tapping takes the invite back; Undo sends it again.
        TeamLink.inviteSent => OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
              final undo = undoSnackBar(context, l10n.teamInviteTakenBack, () => changeTeam(context, ref, (repository) => repository.invite(personId)));
              await changeTeam(context, ref, (repository) => repository.endLink(leaderId: me, memberId: personId));
              messenger.showSnackBar(undo);
            },
            icon: const Icon(Icons.schedule),
            label: Text(l10n.teamInviteSent),
          ),
        TeamLink.invitedMe => FilledButton.icon(
            onPressed: () => changeTeam(context, ref, (repository) => repository.accept(personId)),
            icon: const Icon(Icons.group_add_outlined),
            label: Text(l10n.teamJoin),
          ),
        TeamLink.myMember => Chip(avatar: const Icon(Icons.check), label: Text(l10n.teamInYourTeam)),
        TeamLink.myLeader => Chip(avatar: const Icon(Icons.check), label: Text(l10n.teamYourLeader)),
      },
    );
  }
}
