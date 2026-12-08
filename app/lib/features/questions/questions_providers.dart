import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/paged_list.dart';
import 'question.dart';
import 'questions_repository.dart';

/// Which questions the Q&A list shows: its order, and one topic or all (null).
typedef QaQuery = ({QaSort sort, QaTopic? topic});

final questionsProvider = AsyncNotifierProvider.autoDispose
    .family<QuestionsController, PagedList<Question>, QaQuery>(
      QuestionsController.new,
    );

class QuestionsController extends PagedListController<Question> {
  QuestionsController(this.query);

  final QaQuery query;
  final Set<String> _upvotesInFlight = {};

  @override
  int get pageSize => qaPageSize;

  @override
  Future<List<Question>> fetchPage(Question? after) => ref
      .read(questionsRepositoryProvider)
      .questions(sort: query.sort, topic: query.topic, after: after);

  /// Upvotes or takes back the upvote: shown at once, put back if saving fails (the error is rethrown).
  Future<void> toggleUpvote(Question question) async {
    if (!_upvotesInFlight.add(question.id)) return;
    final upvoted = !question.upvotedByMe;
    updateWhere(
      (item) => item.id == question.id,
      (item) => item.withUpvote(upvoted),
    );
    try {
      await ref
          .read(questionsRepositoryProvider)
          .upvoteQuestion(question.id, upvote: upvoted);
    } catch (_) {
      updateWhere(
        (item) => item.id == question.id,
        (item) => item.withUpvote(!upvoted),
      );
      rethrow;
    } finally {
      _upvotesInFlight.remove(question.id);
    }
  }
}

/// One question, for its own screen.
final questionProvider = FutureProvider.autoDispose.family<Question, String>(
  (ref, questionId) =>
      ref.watch(questionsRepositoryProvider).question(questionId),
);

/// A question's answers, most upvoted first, with the reader's new ones added at the end.
final answersProvider = AsyncNotifierProvider.autoDispose
    .family<AnswersController, PagedList<Answer>, String>(
      AnswersController.new,
    );

class AnswersController extends PagedListController<Answer> {
  AnswersController(this.questionId);

  final String questionId;
  final Set<String> _upvotesInFlight = {};

  @override
  int get pageSize => qaPageSize;

  @override
  Future<List<Answer>> fetchPage(Answer? after) =>
      ref.read(questionsRepositoryProvider).answers(questionId, after: after);

  /// Saves the answer and shows it. Throws if it cannot be saved.
  Future<void> add(String body) async {
    final answer = await ref
        .read(questionsRepositoryProvider)
        .answer(questionId, body);
    append(answer, isSame: (existing) => existing.id == answer.id);
    ref.invalidate(questionProvider(questionId));
  }

  Future<void> toggleUpvote(Answer answer) async {
    if (!_upvotesInFlight.add(answer.id)) return;
    final upvoted = !answer.upvotedByMe;
    updateWhere(
      (item) => item.id == answer.id,
      (item) => item.withUpvote(upvoted),
    );
    try {
      await ref
          .read(questionsRepositoryProvider)
          .upvoteAnswer(answer.id, upvote: upvoted);
    } catch (_) {
      updateWhere(
        (item) => item.id == answer.id,
        (item) => item.withUpvote(!upvoted),
      );
      rethrow;
    } finally {
      _upvotesInFlight.remove(answer.id);
    }
  }
}
