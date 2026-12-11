import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:vrent/features/messaging/models/chat_conversation.dart';
import 'package:vrent/features/messaging/models/chat_message.dart';

void main() {
  const conversation = ChatConversation(
    id: 'property1__renter1',
    renterId: 'renter1',
    ownerId: 'owner1',
    propertyId: 'property1',
    propertyTitle: 'Test Boarding House',
    renterName: 'Test Renter',
    ownerName: 'Test Owner',
    renterUnreadCount: 3,
    ownerUnreadCount: 5,
  );

  group('ChatConversation', () {
    test('valid conversation', () {
      expect(conversation.isValid, isTrue);
    });

    test('contains both participants', () {
      expect(conversation.participantIds, ['renter1', 'owner1']);
    });

    test('recognizes renter', () {
      expect(conversation.isParticipant('renter1'), isTrue);
    });

    test('recognizes owner', () {
      expect(conversation.isParticipant('owner1'), isTrue);
    });

    test('rejects stranger', () {
      expect(conversation.isParticipant('stranger'), isFalse);
    });

    test('rejects empty user ID', () {
      expect(conversation.isParticipant(''), isFalse);
    });

    test('returns owner ID for renter', () {
      expect(conversation.otherParticipantId('renter1'), 'owner1');
    });

    test('returns renter ID for owner', () {
      expect(conversation.otherParticipantId('owner1'), 'renter1');
    });

    test('returns empty participant ID for stranger', () {
      expect(conversation.otherParticipantId('stranger'), isEmpty);
    });

    test('returns owner name for renter', () {
      expect(conversation.otherParticipantName('renter1'), 'Test Owner');
    });

    test('returns renter name for owner', () {
      expect(conversation.otherParticipantName('owner1'), 'Test Renter');
    });

    test('returns renter unread count', () {
      expect(conversation.unreadCount('renter1'), 3);
    });

    test('returns owner unread count', () {
      expect(conversation.unreadCount('owner1'), 5);
    });

    test('stranger has no unread count', () {
      expect(conversation.unreadCount('stranger'), 0);
    });

    test('detects unread messages', () {
      expect(conversation.hasUnreadMessages('renter1'), isTrue);
    });

    test('participant list is immutable', () {
      expect(
        () => conversation.participantIds.add('stranger'),
        throwsUnsupportedError,
      );
    });

    test('rejects identical participants', () {
      const invalid = ChatConversation(
        id: 'invalid',
        renterId: 'user1',
        ownerId: 'user1',
        propertyId: 'property1',
        propertyTitle: 'Test Property',
        renterName: 'User',
        ownerName: 'User',
      );

      expect(invalid.isValid, isFalse);
    });

    test('handles missing Firestore fields', () {
      final result = ChatConversation.fromMap('test', {});

      expect(result.isValid, isFalse);
      expect(result.renterUnreadCount, 0);
      expect(result.ownerUnreadCount, 0);
    });

    test('handles malformed unread counters', () {
      final result = ChatConversation.fromMap('test', {
        'renterUnreadCount': -10,
        'ownerUnreadCount': 'invalid',
      });

      expect(result.renterUnreadCount, 0);
      expect(result.ownerUnreadCount, 0);
    });

    test('converts Firestore timestamps', () {
      final date = DateTime.utc(2026, 1, 1);

      final result = ChatConversation.fromMap('test', {
        'createdAt': Timestamp.fromDate(date),
        'updatedAt': Timestamp.fromDate(date),
      });

      expect(result.createdAt!.isAtSameMomentAs(date), isTrue);

      expect(result.updatedAt!.isAtSameMomentAs(date), isTrue);
    });
  });

  group('ChatMessage', () {
    const message = ChatMessage(
      id: 'message1',
      conversationId: 'property1__renter1',
      senderId: 'renter1',
      text: 'Hello! Is the room available?',
    );

    test('valid text message', () {
      expect(message.isValid, isTrue);
    });

    test('recognizes own message', () {
      expect(message.isMine('renter1'), isTrue);
    });

    test('recognizes incoming message', () {
      expect(message.isMine('owner1'), isFalse);
    });

    test('detects pending message', () {
      expect(message.isPending, isTrue);
    });

    test('detects unread message', () {
      expect(message.isRead, isFalse);
    });

    test('rejects empty message', () {
      expect(ChatMessage.isValidText(''), isFalse);
    });

    test('rejects whitespace-only message', () {
      expect(ChatMessage.isValidText('   '), isFalse);
    });

    test('accepts maximum message length', () {
      expect(ChatMessage.isValidText('a' * 2000), isTrue);
    });

    test('rejects oversized message', () {
      expect(ChatMessage.isValidText('a' * 2001), isFalse);
    });

    test('accepts multiline message', () {
      expect(ChatMessage.isValidText('Hello\nGood morning!'), isTrue);
    });

    test('accepts Unicode message', () {
      expect(ChatMessage.isValidText('Maayong buntag!'), isTrue);
    });

    test('parses text message type', () {
      final result = ChatMessage.fromMap('message1', {'type': 'text'});

      expect(result.type, ChatMessageType.text);
    });

    test('parses system message type', () {
      final result = ChatMessage.fromMap('message1', {'type': 'system'});

      expect(result.isSystemMessage, isTrue);
    });

    test('rejects unknown message type', () {
      final result = ChatMessage.fromMap('message1', {
        'conversationId': 'conversation1',
        'senderId': 'renter1',
        'text': 'Hello',
        'type': 'unsupported',
      });

      expect(result.type, ChatMessageType.unknown);
      expect(result.isValid, isFalse);
    });

    test('detects completed read receipt', () {
      final result = ChatMessage.fromMap('message1', {
        'conversationId': 'conversation1',
        'senderId': 'renter1',
        'text': 'Hello',
        'type': 'text',
        'createdAt': Timestamp.now(),
        'readAt': Timestamp.now(),
      });

      expect(result.isRead, isTrue);
      expect(result.isPending, isFalse);
    });

    test('handles missing Firestore fields', () {
      final result = ChatMessage.fromMap('message1', {});

      expect(result.isValid, isFalse);
    });

    test('handles malformed timestamp', () {
      final result = ChatMessage.fromMap('message1', {
        'createdAt': 'invalid',
        'readAt': 123,
      });

      expect(result.createdAt, isNull);
      expect(result.readAt, isNull);
    });
  });
}
