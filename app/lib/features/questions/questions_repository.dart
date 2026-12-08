import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ignore_duplicate.dart';
import '../../core/time_cursor.dart';
import 'question.dart';

/// How many questions or answers load at a time.
const qaPageSize = 20;

final questionsRepositoryProvider = Provider<QuestionsRepository>(
  (ref) => QuestionsRepository(Supabase.instance.client),
);

/// Reads and writes Q&A. Who can see and write what, and the counts, are decided by the database.
class QuestionsRepository {
  QuestionsRepository(this._client);

  final SupabaseClient _client;

  /// The next [qaPageSize] questions after [after], in [sort] order, of one [topic] or all.
  /// ponytail: upvotes can change between pages, so under Top a question may rarely move across the cursor.
  Future<List<Question>> questions({
    required QaSort sort,
    QaTopic? topic,
    Question? after,
  }) async {
    var query = _client.from('questions').select(Question.columns);
    if (topic != null) query = query.eq('topic', topic.value);
    if (sort == QaSort.unsolved) query = query.isFilter('accepted_answer_id', null);
    if (sort != QaSort.top) {
      final rows = await query.pageByTime(
        afterTime: after?.createdAt,
        afterId: after?.id,
        limit: qaPageSize,
      );
      return rows.map(Question.fromRow).toList();
    }
    if (after != null) {
      final votes = after.upvoteCount;
      final at = after.createdAt.toUtc().toIso8601String();
      query = query
          .lte('upvote_count', votes)
          .or(
            'upvote_count.lt.$votes,and(upvote_count.eq.$votes,created_at.lt.$at),'
            'and(upvote_count.eq.$votes,created_at.eq.$at,id.lt.${after.id})',
          );
    }
    final rows = await query
        .order('upvote_count', ascending: false)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(qaPageSize);
    return rows.map(Question.fromRow).toList();
  }

  Future<Question> question(String questionId) async => Question.fromRow(
    await _client
        .from('questions')
        .select(Question.columns)
        .eq('id', questionId)
        .single(),
  );

  /// A question's answers, most upvoted first, then oldest first.
  Future<List<Answer>> answers(String questionId, {Answer? after}) async {
    var query = _client
        .from('answers')
        .select(Answer.columns)
        .eq('question_id', questionId);
    if (after != null) {
      final votes = after.upvoteCount;
      final at = after.createdAt.toUtc().toIso8601String();
      query = query
          .lte('upvote_count', votes)
          .or(
            'upvote_count.lt.$votes,and(upvote_count.eq.$votes,created_at.gt.$at),'
            'and(upvote_count.eq.$votes,created_at.eq.$at,id.gt.${after.id})',
          );
    }
    final rows = await query
        .order('upvote_count', ascending: false)
        .order('created_at', ascending: true)
        .order('id', ascending: true)
        .limit(qaPageSize);
    return rows.map(Answer.fromRow).toList();
  }

  /// Saves a question and returns its id.
  Future<String> ask({
    required QaTopic topic,
    required String title,
    String? body,
  }) async {
    final row = await _client
        .from('questions')
        .insert({'topic': topic.value, 'title': title, 'body': body})
        .select('id')
        .single();
    return row['id'] as String;
  }

  /// Saves an answer and returns it as others will see it.
  Future<Answer> answer(String questionId, String body) async => Answer.fromRow(
    await _client
        .from('answers')
        .insert({'question_id': questionId, 'body': body})
        .select(Answer.columns)
        .single(),
  );

  /// Upvoting twice (a retry) is not an error.
  Future<void> upvoteQuestion(String questionId, {required bool upvote}) async {
    final votes = _client.from('question_votes');
    if (upvote) {
      await ignoreDuplicate(votes.insert({'question_id': questionId}));
    } else {
      await votes.delete().eq('question_id', questionId);
    }
  }

  Future<void> upvoteAnswer(String answerId, {required bool upvote}) async {
    final votes = _client.from('answer_votes');
    if (upvote) {
      await ignoreDuplicate(votes.insert({'answer_id': answerId}));
    } else {
      await votes.delete().eq('answer_id', answerId);
    }
  }

  /// Marks the answer that solved the reader's own question. The server refuses anyone else.
  Future<void> acceptAnswer(String answerId) =>
      _client.rpc<void>('accept_answer', params: {'target_answer': answerId});
}
