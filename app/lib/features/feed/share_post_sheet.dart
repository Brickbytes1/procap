import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/file_sharer.dart';
import '../../core/friendly_error_message.dart';
import '../../core/random_uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/emoji_button.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_service.dart';
import '../chat/chat_message.dart';
import '../chat/chat_repository.dart';
import '../chat/chats_controller.dart';
import '../network/network_providers.dart';
import '../profile/profile_photo.dart';

/// Someone (or a group) a post can be sent to: an existing chat, or a person the reader follows.
typedef _Target = ({String name, String? photoPath, String? conversationId, String? personId});

/// Instagram's share sheet: search, tick one or more of the people you chat with or follow, add a message if you like, then
/// Send; each gets the post as a card in their chat. With nobody ticked, "Share to other apps" sends [text] (the post
/// with its link) to WhatsApp and the rest.
class SharePostSheet extends ConsumerStatefulWidget {
  const SharePostSheet({super.key, required this.postId, required this.text});

  final String postId;
  final String text;

  @override
  ConsumerState<SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends ConsumerState<SharePostSheet> {
  final Set<_Target> _picked = {};
  final _note = TextEditingController();
  String _query = '';
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// Sends to everyone ticked. Those that went through are unticked, so a retry after an error sends only the rest.
  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final me = ref.read(authServiceProvider).currentUserId;
    if (me == null) return;
    final note = _note.text.trim();
    final chats = ref.read(chatRepositoryProvider);
    setState(() => _sending = true);
    try {
      for (final target in [..._picked]) {
        final conversationId = target.conversationId ?? await chats.startDirectChat(target.personId!);
        await chats.send(ChatMessage(
          id: randomUuid(),
          conversationId: conversationId,
          senderId: me,
          kind: MessageKind.post,
          postId: widget.postId,
          body: note.isEmpty ? null : note,
          createdAt: DateTime.now().toUtc(),
          status: MessageStatus.sending,
        ));
        if (mounted) setState(() => _picked.remove(target));
      }
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.messageSentLabel)));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error, l10n))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Chats first (newest first), then the people you follow you have no direct chat with yet.
  List<_Target> _targets() {
    final me = ref.watch(authServiceProvider).currentUserId;
    final chats = ref.watch(chatsProvider).value?.chats ?? const [];
    final following = me == null ? null : ref.watch(followListProvider((personId: me, followers: false))).value?.items;
    final chatted = {for (final chat in chats) ?chat.otherPersonId};
    return [
      for (final chat in chats)
        (name: chat.groupTitle ?? chat.otherName ?? '', photoPath: chat.otherPhotoPath, conversationId: chat.conversationId, personId: chat.otherPersonId),
      for (final person in following ?? const [])
        if (!chatted.contains(person.id)) (name: person.fullName, photoPath: person.photoPath, conversationId: null, personId: person.id),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final everyone = _targets();
    final query = _query.trim().toLowerCase();
    // Ticked people stay ticked while a search hides them.
    final targets = query.isEmpty ? everyone : [for (final target in everyone) if (target.name.toLowerCase().contains(query)) target];
    return Padding(
      // Lifts the message box above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.x4, Spacing.x2, Spacing.x4, Spacing.x2),
                child: Text(l10n.sendTo, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (everyone.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Spacing.x4, 0, Spacing.x4, Spacing.x2),
                  child: TextField(
                    onChanged: (text) => setState(() => _query = text),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.searchChats,
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
              Flexible(
                child: targets.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(Spacing.x6),
                        child: Text(everyone.isEmpty ? l10n.shareNoPeople : l10n.noMatchingPeople, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                      )
                    // A row at a time as it scrolls: everyone you chat with and follow can be a long list.
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: targets.length,
                        itemBuilder: (context, index) {
                          final target = targets[index];
                          return CheckboxListTile(
                            value: _picked.contains(target),
                            onChanged: _sending
                                ? null
                                : (picked) => setState(() => picked == true ? _picked.add(target) : _picked.remove(target)),
                            secondary: ProfileAvatar(photoPath: target.photoPath, radius: 22),
                            title: Text(target.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(Spacing.x4),
                child: _picked.isEmpty
                    ? OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        onPressed: () {
                          Navigator.of(context).pop();
                          ref.read(fileSharerProvider).shareText(widget.text).ignore();
                        },
                        icon: const Icon(Icons.ios_share),
                        label: Text(l10n.shareToOtherApps),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Spacing.x3,
                        children: [
                          TextField(
                            controller: _note,
                            enabled: !_sending,
                            maxLength: 1000,
                            minLines: 1,
                            maxLines: 3,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: l10n.shareNoteHint,
                              counterText: '',
                              suffixIcon: EmojiButton(controller: _note, maxLength: 1000),
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            onPressed: _sending ? null : _send,
                            icon: _sending
                                ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.send_outlined),
                            label: Text(l10n.sendButton),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
