import 'package:procap/features/questions/question.dart';
import 'package:procap/features/questions/questions_repository.dart';

import 'fake_auth_service.dart';

/// Q&A in memory, for tests. Sorting and topics behave like the server's; votes and accepts update the rows.
class FakeQuestionsRepository implements QuestionsRepository {
  FakeQuestionsRepository({List<Question>? questions}) : stored = questions ?? [];

  final List<Question> stored;
  final Map<String, List<Answer>> answersByQuestion = {};
  int _nextId = 1;

  @override
  Future<List<Question>> questions({required QaSort sort, QaTopic? topic, Question? after}) async {
    final matching = [
      for (final question in stored)
        if ((topic == null || question.topic == topic) && (sort != QaSort.unsolved || !question.isSolved)) question,
    ];
    matching.sort((a, b) => sort == QaSort.top && a.upvoteCount != b.upvoteCount
        ? b.upvoteCount.compareTo(a.upvoteCount)
        : b.createdAt.compareTo(a.createdAt));
    return after == null ? matching : const [];
  }

  @override
  Future<Question> question(String questionId) async => stored.firstWhere((question) => question.id == questionId);

  @override
  Future<List<Answer>> answers(String questionId, {Answer? after}) async =>
      after == null ? [...?answersByQuestion[questionId]] : const [];

  @override
  Future<String> ask({required QaTopic topic, required String title, String? body}) async {
    final id = 'q${_nextId++}';
    stored.add(Question(
      id: id,
      authorId: FakeAuthService.userId,
      authorName: 'Asha Sharma',
      topic: topic,
      title: title,
      body: body,
      upvoteCount: 0,
      answerCount: 0,
      createdAt: DateTime.now(),
      upvotedByMe: false,
    ));
    return id;
  }

  @override
  Future<Answer> answer(String questionId, String body) async {
    final answer = Answer(
      id: 'a${_nextId++}',
      questionId: questionId,
      authorId: FakeAuthService.userId,
      authorName: 'Asha Sharma',
      body: body,
      upvoteCount: 0,
      createdAt: DateTime.now(),
      upvotedByMe: false,
    );
    (answersByQuestion[questionId] ??= []).add(answer);
    final index = stored.indexWhere((question) => question.id == questionId);
    stored[index] = stored[index].withAnswerAdded();
    return answer;
  }

  @override
  Future<void> upvoteQuestion(String questionId, {required bool upvote}) async {
    final index = stored.indexWhere((question) => question.id == questionId);
    stored[index] = stored[index].withUpvote(upvote);
  }

  @override
  Future<void> upvoteAnswer(String answerId, {required bool upvote}) async {}

  @override
  Future<void> acceptAnswer(String answerId) async {
    final answer = answersByQuestion.values.expand((answers) => answers).firstWhere((answer) => answer.id == answerId);
    final index = stored.indexWhere((question) => question.id == answer.questionId);
    if (stored[index].authorId != FakeAuthService.userId) throw StateError('not_your_question');
    stored[index] = stored[index].withAccepted(answerId);
  }
}
