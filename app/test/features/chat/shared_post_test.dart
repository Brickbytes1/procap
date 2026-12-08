import 'package:flutter_test/flutter_test.dart';
import 'package:procap/features/chat/chat_message.dart';
import 'package:procap/features/chat/chat_repository.dart';
import 'package:procap/features/feed/post_card.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_feed_repository.dart';
import '../../support/pump_app.dart';

/// A post shared into a chat shows as a card that opens the post; a post the reader cannot see says so.
void main() {
  const ravi = 'b0000000-0000-0000-0000-000000000002';
  const chatId = 'chat-with-$ravi';

  ChatMessage sharedPost(String id, String postId, {String? note}) => ChatMessage(
        id: id,
        conversationId: chatId,
        senderId: ravi,
        kind: MessageKind.post,
        postId: postId,
        body: note,
        createdAt: DateTime.now().toUtc(),
      );

  Future<void> openChat(WidgetTester tester, List<ChatMessage> messages) async {
    usePhoneScreen(tester);
    final chats = FakeChatRepository(chats: [sampleChat(preview: '', kind: MessageKind.post)])
      ..infos[chatId] = const ChatInfo(members: [me, ChatMember(id: ravi, name: 'Ravi Meena')])
      ..messages[chatId] = messages;
    await pumpProCapApp(
      tester,
      chats: chats,
      feeds: FakeFeedRepository(posts: [samplePost(id: 'p1', body: 'Plot near the ring road', authorName: 'Neha Jain')]),
    );
    await tester.tap(navButton('Chat'));
    await tester.pumpAndSettle();
  }

  testWidgets('the chat list says Shared a post', (tester) async {
    await openChat(tester, []);
    expect(find.text('↗ Shared a post'), findsOneWidget);
  });

  testWidgets('a shared post shows as a card with its note, and opens the post', (tester) async {
    await openChat(tester, [sharedPost('m1', 'p1', note: 'Look at this one')]);
    await tester.tap(find.text('Ravi Meena'));
    await tester.pumpAndSettle();

    expect(find.text('Neha Jain'), findsOneWidget, reason: 'the card names the author');
    expect(find.text('Plot near the ring road'), findsOneWidget);
    expect(find.text('Look at this one'), findsOneWidget, reason: 'the note shows under the card');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    await tester.tap(find.bySemanticsLabel(RegExp("^Neha Jain's post")));
    await tester.pumpAndSettle();
    expect(find.byType(PostCard), findsOneWidget, reason: 'the post opens with its likes and comments');
  });

  testWidgets('a post the reader cannot see says it is unavailable', (tester) async {
    await openChat(tester, [sharedPost('m1', 'gone')]);
    await tester.tap(find.text('Ravi Meena'));
    await tester.pumpAndSettle();
    expect(find.text("This post isn't available"), findsOneWidget);
  });
}
