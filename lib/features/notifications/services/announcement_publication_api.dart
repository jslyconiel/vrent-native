import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AnnouncementPublicationResult {
  final String announcementId;
  final bool alreadyPublished;
  final int recipientCount;

  const AnnouncementPublicationResult({
    required this.announcementId,
    required this.alreadyPublished,
    required this.recipientCount,
  });
}

class AnnouncementPublicationApi {
  static const bool _usingEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  static const bool _publicationRequested = bool.fromEnvironment(
    'ENABLE_OWNER_ANNOUNCEMENT_PUBLICATION',
    defaultValue: false,
  );

  static const String _baseUrl = String.fromEnvironment(
    'MEDIA_API_URL',
    defaultValue: '',
  );

  static bool get enabled => _usingEmulators && _publicationRequested;

  Future<AnnouncementPublicationResult> publish({
    required String announcementId,
    required String currentUserId,
  }) async {
    if (!enabled) {
      throw StateError('Publication is unavailable.');
    }

    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(announcementId)) {
      throw ArgumentError('Invalid announcement ID.');
    }

    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;

    if (user == null || user.uid != currentUserId) {
      throw StateError('Invalid user session.');
    }

    final base = Uri.tryParse(_baseUrl);

    if (base == null ||
        base.scheme != 'http' ||
        !['localhost', '127.0.0.1', '10.0.2.2'].contains(base.host) ||
        base.port != 8787 ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.path.isNotEmpty && base.path != '/')) {
      throw StateError('Invalid emulator API address.');
    }

    final token = await user.getIdToken(true);

    if (token == null ||
        token.isEmpty ||
        auth.currentUser?.uid != currentUserId) {
      throw StateError('Session expired.');
    }

    final uri = base.replace(
      pathSegments: ['announcements', announcementId, 'publish'],
    );

    final client = http.Client();

    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        })
        ..body = '{}';

      final streamed = await client
          .send(request)
          .timeout(const Duration(seconds: 60));

      final response = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 30));

      if (auth.currentUser?.uid != currentUserId) {
        throw StateError('User session changed.');
      }

      if (response.statusCode != 200) {
        throw StateError('Announcement publication failed.');
      }

      final data = jsonDecode(response.body);

      if (data is! Map<String, dynamic> ||
          data['success'] != true ||
          data['published'] != true ||
          data['announcementId'] != announcementId) {
        throw StateError('Invalid publication response.');
      }

      return AnnouncementPublicationResult(
        announcementId: announcementId,
        alreadyPublished: data['alreadyPublished'] == true,
        recipientCount: data['recipientCount'] is int
            ? data['recipientCount'] as int
            : 0,
      );
    } finally {
      client.close();
    }
  }
}
