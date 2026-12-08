import '../../l10n/app_localizations.dart';

/// The Q&A topics (the same list as the database).
enum QaTopic {
  reraLegal('rera_legal'),
  homeLoans('home_loans'),
  taxesFees('taxes_fees'),
  rentals('rentals'),
  land('land'),
  society('society');

  const QaTopic(this.value);

  /// The name stored in the database.
  final String value;

  static QaTopic fromValue(String value) =>
      values.firstWhere((topic) => topic.value == value);

  String label(AppLocalizations l10n) => switch (this) {
    QaTopic.reraLegal => l10n.topicReraLegal,
    QaTopic.homeLoans => l10n.topicHomeLoans,
    QaTopic.taxesFees => l10n.topicTaxesFees,
    QaTopic.rentals => l10n.topicRentals,
    QaTopic.land => l10n.topicLand,
    QaTopic.society => l10n.topicSociety,
  };
}

/// How the Q&A list is ordered: most upvoted, newest, or newest still without an accepted answer.
enum QaSort { top, newest, unsolved }

/// One question in the Q&A list.
class Question {
  const Question({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorPhotoPath,
    required this.topic,
    required this.title,
    this.body,
    required this.upvoteCount,
    required this.answerCount,
    this.acceptedAnswerId,
    required this.createdAt,
    required this.upvotedByMe,
  });

  /// `my_vote` holds the reader's own upvote, if any: people can read only their own votes.
  static const columns =
      'id, topic, title, body, upvote_count, answer_count, accepted_answer_id, created_at, '
      'author:profiles!questions_author_id_fkey!inner(id, full_name, avatar_path), my_vote:question_votes(user_id)';

  factory Question.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return Question(
      id: row['id'] as String,
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
      topic: QaTopic.fromValue(row['topic'] as String),
      title: row['title'] as String,
      body: row['body'] as String?,
      upvoteCount: row['upvote_count'] as int,
      answerCount: row['answer_count'] as int,
      acceptedAnswerId: row['accepted_answer_id'] as String?,
      createdAt: DateTime.parse(row['created_at'] as String),
      upvotedByMe: (row['my_vote'] as List<dynamic>).isNotEmpty,
    );
  }

  final String id;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final QaTopic topic;
  final String title;
  final String? body;
  final int upvoteCount;
  final int answerCount;
  final String? acceptedAnswerId;
  final DateTime createdAt;
  final bool upvotedByMe;

  bool get isSolved => acceptedAnswerId != null;

  Question withUpvote(bool upvoted) => upvoted == upvotedByMe
      ? this
      : _copy(
          upvotedByMe: upvoted,
          upvoteCount: upvoteCount + (upvoted ? 1 : -1),
        );

  Question withAnswerAdded() => _copy(answerCount: answerCount + 1);

  Question withAccepted(String answerId) => _copy(acceptedAnswerId: answerId);

  Question _copy({
    bool? upvotedByMe,
    int? upvoteCount,
    int? answerCount,
    String? acceptedAnswerId,
  }) => Question(
    id: id,
    authorId: authorId,
    authorName: authorName,
    authorPhotoPath: authorPhotoPath,
    topic: topic,
    title: title,
    body: body,
    upvoteCount: upvoteCount ?? this.upvoteCount,
    answerCount: answerCount ?? this.answerCount,
    acceptedAnswerId: acceptedAnswerId ?? this.acceptedAnswerId,
    createdAt: createdAt,
    upvotedByMe: upvotedByMe ?? this.upvotedByMe,
  );
}

/// One answer under a question.
class Answer {
  const Answer({
    required this.id,
    required this.questionId,
    required this.authorId,
    required this.authorName,
    this.authorPhotoPath,
    required this.body,
    required this.upvoteCount,
    required this.createdAt,
    required this.upvotedByMe,
  });

  static const columns =
      'id, question_id, body, upvote_count, created_at, '
      'author:profiles!answers_author_id_fkey!inner(id, full_name, avatar_path), my_vote:answer_votes(user_id)';

  factory Answer.fromRow(Map<String, dynamic> row) {
    final author = row['author'] as Map<String, dynamic>;
    return Answer(
      id: row['id'] as String,
      questionId: row['question_id'] as String,
      authorId: author['id'] as String,
      authorName: author['full_name'] as String,
      authorPhotoPath: author['avatar_path'] as String?,
      body: row['body'] as String,
      upvoteCount: row['upvote_count'] as int,
      createdAt: DateTime.parse(row['created_at'] as String),
      upvotedByMe: (row['my_vote'] as List<dynamic>).isNotEmpty,
    );
  }

  final String id;
  final String questionId;
  final String authorId;
  final String authorName;
  final String? authorPhotoPath;
  final String body;
  final int upvoteCount;
  final DateTime createdAt;
  final bool upvotedByMe;

  Answer withUpvote(bool upvoted) => upvoted == upvotedByMe
      ? this
      : Answer(
          id: id,
          questionId: questionId,
          authorId: authorId,
          authorName: authorName,
          authorPhotoPath: authorPhotoPath,
          body: body,
          upvoteCount: upvoteCount + (upvoted ? 1 : -1),
          createdAt: createdAt,
          upvotedByMe: upvoted,
        );
}
