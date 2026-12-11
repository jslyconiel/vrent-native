import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_conversation.dart';
import '../models/chat_message.dart';

class ChatRepository {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  ChatRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _db.collection('conversations');

  String get _uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in first.');
    }

    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> _conversationRef(
    String conversationId,
  ) {
    _validateId(conversationId);
    return _conversations.doc(conversationId);
  }

  CollectionReference<Map<String, dynamic>> _messages(String conversationId) {
    return _conversationRef(conversationId).collection('messages');
  }

  void _validateId(String value) {
    if (value.isEmpty ||
        value.contains('/') ||
        value == '.' ||
        value == '..' ||
        value.length > 500) {
      throw ArgumentError('Invalid document ID.');
    }
  }

  void _ensureSession(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Your session has changed.');
    }
  }

  String buildConversationId({
    required String propertyId,
    required String renterId,
  }) {
    _validateId(propertyId);
    _validateId(renterId);

    return '${propertyId}__$renterId';
  }

  // CREATE OR OPEN CONVERSATION

  Future<String> openPropertyConversation({
    required String propertyId,
    required String propertyTitle,
    required String ownerId,
    required String ownerName,
    required String renterName,
  }) async {
    final uid = _uid;

    _validateId(propertyId);
    _validateId(ownerId);

    if (uid == ownerId) {
      throw StateError('You cannot message yourself.');
    }

    if (propertyTitle.trim().isEmpty ||
        ownerName.trim().isEmpty ||
        renterName.trim().isEmpty) {
      throw ArgumentError('Conversation information is incomplete.');
    }

    final conversationId = buildConversationId(
      propertyId: propertyId,
      renterId: uid,
    );

    final reference = _conversationRef(conversationId);

    // Attempt creation first because the current
    // security rules deny reads of missing documents.
    try {
      _ensureSession(uid);

      await reference.set({
        'renterId': uid,
        'ownerId': ownerId,
        'propertyId': propertyId,
        'propertyTitle': propertyTitle,
        'renterName': renterName,
        'ownerName': ownerName,
        'participantIds': [uid, ownerId],
        'lastMessage': '',
        'lastMessageId': '',
        'lastReadMessageId': '',
        'lastSenderId': '',
        'renterUnreadCount': 0,
        'ownerUnreadCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _ensureSession(uid);

      return conversationId;
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') {
        rethrow;
      }

      _ensureSession(uid);

      final snapshot = await reference.get(
        const GetOptions(source: Source.server),
      );

      _ensureSession(uid);

      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        rethrow;
      }

      final conversation = ChatConversation.fromMap(snapshot.id, data);

      if (!conversation.isValid ||
          conversation.renterId != uid ||
          conversation.ownerId != ownerId ||
          conversation.propertyId != propertyId) {
        throw StateError('Conversation identity mismatch.');
      }

      return conversationId;
    }
  }

  // REAL-TIME INBOX

  Stream<List<ChatConversation>> watchConversations({required bool isOwner}) {
    final uid = _uid;

    final participantField = isOwner ? 'ownerId' : 'renterId';

    return _conversations
        .where(participantField, isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          final conversations = snapshot.docs
              .map(
                (document) =>
                    ChatConversation.fromMap(document.id, document.data()),
              )
              .where(
                (conversation) =>
                    conversation.isValid && conversation.isParticipant(uid),
              )
              .toList();

          conversations.sort((a, b) {
            final first = a.updatedAt?.millisecondsSinceEpoch ?? 0;

            final second = b.updatedAt?.millisecondsSinceEpoch ?? 0;

            final result = second.compareTo(first);

            return result != 0 ? result : a.id.compareTo(b.id);
          });

          return List.unmodifiable(conversations);
        });
  }

  // WATCH INDIVIDUAL CONVERSATION

  Stream<ChatConversation?> watchConversation(String conversationId) {
    final uid = _uid;

    return _conversationRef(conversationId).snapshots().map((snapshot) {
      _ensureSession(uid);

      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        return null;
      }

      final conversation = ChatConversation.fromMap(snapshot.id, data);

      if (!conversation.isValid || !conversation.isParticipant(uid)) {
        throw StateError('Conversation access denied.');
      }

      return conversation;
    });
  }

  // REAL-TIME MESSAGES

  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    int limit = 50,
  }) {
    final uid = _uid;

    if (limit < 1 || limit > 200) {
      throw ArgumentError('Message limit must be between 1 and 200.');
    }

    return _messages(conversationId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          final messages = snapshot.docs
              .map(
                (document) => ChatMessage.fromMap(document.id, document.data()),
              )
              .where(
                (message) =>
                    message.isValid && message.conversationId == conversationId,
              )
              .toList();

          return List.unmodifiable(messages);
        });
  }

  // SEND MESSAGE ATOMICALLY

  Future<String> sendMessage({
    required String conversationId,
    required String text,
  }) async {
    final uid = _uid;
    final normalized = text.trim();

    if (!ChatMessage.isValidText(normalized)) {
      throw ArgumentError('Enter a message of 1 to 2000 characters.');
    }

    final conversationRef = _conversationRef(conversationId);

    final messageRef = _messages(conversationId).doc();

    await _db.runTransaction((transaction) async {
      _ensureSession(uid);

      final snapshot = await transaction.get(conversationRef);

      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        throw StateError('Conversation no longer exists.');
      }

      final conversation = ChatConversation.fromMap(snapshot.id, data);

      if (!conversation.isValid || !conversation.isParticipant(uid)) {
        throw StateError('Conversation access denied.');
      }

      final recipientField = uid == conversation.renterId
          ? 'ownerUnreadCount'
          : 'renterUnreadCount';

      final recipientCount = data[recipientField];

      if (recipientCount is! int ||
          recipientCount < 0 ||
          recipientCount >= 1000000) {
        throw StateError('Invalid recipient unread count.');
      }

      _ensureSession(uid);

      transaction.set(messageRef, {
        'conversationId': conversationId,
        'senderId': uid,
        'text': normalized,
        'type': 'text',
        'createdAt': FieldValue.serverTimestamp(),
        'readAt': null,
      });

      transaction.update(conversationRef, {
        'lastMessage': normalized,
        'lastMessageId': messageRef.id,
        'lastSenderId': uid,
        recipientField: recipientCount + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    _ensureSession(uid);

    return messageRef.id;
  }

  // MARK ONE MESSAGE AS READ

  Future<bool> markMessageRead({
    required String conversationId,
    required String messageId,
  }) async {
    final uid = _uid;

    _validateId(messageId);

    final conversationRef = _conversationRef(conversationId);

    final messageRef = _messages(conversationId).doc(messageId);

    return _db.runTransaction<bool>((transaction) async {
      _ensureSession(uid);

      final conversationSnapshot = await transaction.get(conversationRef);

      final messageSnapshot = await transaction.get(messageRef);

      final conversationData = conversationSnapshot.data();

      final messageData = messageSnapshot.data();

      if (conversationData == null || messageData == null) {
        return false;
      }

      final conversation = ChatConversation.fromMap(
        conversationSnapshot.id,
        conversationData,
      );

      final message = ChatMessage.fromMap(messageSnapshot.id, messageData);

      if (!conversation.isValid || !conversation.isParticipant(uid)) {
        throw StateError('Conversation access denied.');
      }

      if (!message.isValid ||
          message.conversationId != conversationId ||
          !conversation.isParticipant(message.senderId) ||
          message.isMine(uid) ||
          message.isRead ||
          message.isPending) {
        return false;
      }

      final unreadField = uid == conversation.renterId
          ? 'renterUnreadCount'
          : 'ownerUnreadCount';

      final unreadCount = conversationData[unreadField];

      if (unreadCount is! int || unreadCount <= 0) {
        throw StateError('Unread count is inconsistent.');
      }

      _ensureSession(uid);

      transaction.update(messageRef, {'readAt': FieldValue.serverTimestamp()});

      transaction.update(conversationRef, {
        'lastReadMessageId': messageId,
        unreadField: unreadCount - 1,
      });

      return true;
    });
  }

  // MARK LOADED INCOMING MESSAGES AS READ

  Future<int> markLoadedMessagesRead({
    required String conversationId,
    required Iterable<ChatMessage> messages,
  }) async {
    final uid = _uid;
    var markedCount = 0;

    final processed = <String>{};

    for (final message in messages) {
      _ensureSession(uid);

      if (!message.isValid ||
          message.conversationId != conversationId ||
          message.isMine(uid) ||
          message.isRead ||
          message.isPending ||
          !processed.add(message.id)) {
        continue;
      }

      final marked = await markMessageRead(
        conversationId: conversationId,
        messageId: message.id,
      );

      if (marked) {
        markedCount++;
      }
    }

    return markedCount;
  }
}
