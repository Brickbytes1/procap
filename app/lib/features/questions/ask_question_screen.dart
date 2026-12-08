import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/friendly_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/button_spinner.dart';
import '../../core/widgets/emoji_button.dart';
import '../../l10n/app_localizations.dart';
import 'question.dart';
import 'questions_providers.dart';
import 'questions_repository.dart';

/// Ask the community: a topic, the question, and optional details. One main action, Ask.
class AskQuestionScreen extends ConsumerStatefulWidget {
  const AskQuestionScreen({super.key});

  @override
  ConsumerState<AskQuestionScreen> createState() => _AskQuestionScreenState();
}

class _AskQuestionScreenState extends ConsumerState<AskQuestionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  QaTopic _topic = QaTopic.reraLegal;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final body = _body.text.trim();
      final id = await ref
          .read(questionsRepositoryProvider)
          .ask(
            topic: _topic,
            title: _title.text.trim(),
            body: body.isEmpty ? null : body,
          );
      ref.invalidate(questionsProvider);
      if (mounted) context.pushReplacement('/home/questions/$id');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              friendlyErrorMessage(error, AppLocalizations.of(context)),
            ),
          ),
        );
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.askQuestion)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(Spacing.x4),
          children: [
            Text(
              l10n.topicLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.x2),
            Wrap(
              spacing: Spacing.x2,
              runSpacing: Spacing.x2,
              children: [
                for (final topic in QaTopic.values)
                  ChoiceChip(
                    label: Text(topic.label(l10n)),
                    selected: _topic == topic,
                    onSelected: (_) => setState(() => _topic = topic),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.x6),
            TextFormField(
              controller: _title,
              maxLength: 150,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.questionTitleLabel,
                suffixIcon: EmojiButton(controller: _title, maxLength: 150),
              ),
              validator: (value) => (value?.trim().length ?? 0) < 10
                  ? l10n.questionTitleError
                  : null,
            ),
            const SizedBox(height: Spacing.x3),
            TextFormField(
              controller: _body,
              maxLength: 2000,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.questionDetailsLabel,
                suffixIcon: EmojiButton(controller: _body, maxLength: 2000),
              ),
            ),
            const SizedBox(height: Spacing.x6),
            FilledButton(
              onPressed: _saving ? null : _ask,
              child: _saving ? const ButtonSpinner() : Text(l10n.ask),
            ),
          ],
        ),
      ),
    );
  }
}
