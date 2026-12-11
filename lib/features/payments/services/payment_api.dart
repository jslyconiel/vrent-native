import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../models/app_receipt.dart';
import '../models/payment_types.dart';

class PaymentApiException implements Exception {
  final String message;
  final int? statusCode;

  const PaymentApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class PaymentApi {
  static const bool usingEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  static const bool testingRequested = bool.fromEnvironment(
    'ENABLE_VRENT_PAYMENTS',
    defaultValue: false,
  );

  static const String _baseUrl = String.fromEnvironment(
    'MEDIA_API_URL',
    defaultValue: '',
  );

  static bool get enabled => usingEmulators && testingRequested;

  final FirebaseAuth _auth;
  final http.Client _client;
  final bool _ownsClient;

  PaymentApi({FirebaseAuth? auth, http.Client? client})
    : _auth = auth ?? FirebaseAuth.instance,
      _client = client ?? http.Client(),
      _ownsClient = client == null;

  static String createRequestId() {
    final random = Random.secure();

    return List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  void _validateId(String id) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      throw const PaymentApiException('Invalid payment reference.');
    }
  }

  Uri _buildUri(String path) {
    if (!enabled) {
      throw const PaymentApiException(
        'Payment services are currently disabled.',
      );
    }

    final base = Uri.tryParse(_baseUrl);

    const allowedHosts = ['localhost', '127.0.0.1', '10.0.2.2'];

    if (base == null ||
        base.scheme != 'http' ||
        !allowedHosts.contains(base.host) ||
        base.port != 8787 ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.path.isNotEmpty && base.path != '/')) {
      throw const PaymentApiException('Invalid payment server configuration.');
    }

    return base.replace(path: path);
  }

  Future<Map<String, dynamic>> _request({
    required String method,
    required String path,
    Map<String, dynamic>? body,
  }) async {
    final uri = _buildUri(path);

    final user = _auth.currentUser;

    if (user == null) {
      throw const PaymentApiException('Please sign in to continue.');
    }

    final userId = user.uid;

    try {
      final token = await user
          .getIdToken(true)
          .timeout(const Duration(seconds: 20));

      if (token == null || token.isEmpty) {
        throw const PaymentApiException('Unable to authenticate your session.');
      }

      if (_auth.currentUser?.uid != userId) {
        throw const PaymentApiException('Your session has changed.');
      }

      final request = http.Request(method, uri);

      request.followRedirects = false;
      request.maxRedirects = 0;

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'Cache-Control': 'no-store',
      });

      if (body != null) {
        request.headers['Content-Type'] = 'application/json';

        request.body = jsonEncode(body);
      }

      final streamedResponse = await _client
          .send(request)
          .timeout(const Duration(seconds: 60));

      final response = await http.Response.fromStream(streamedResponse)
          .timeout(const Duration(seconds: 30));

      if (_auth.currentUser?.uid != userId) {
        throw const PaymentApiException('Your session has changed.');
      }

      if (response.statusCode == 401) {
        throw const PaymentApiException(
          'Your session has expired.',
          statusCode: 401,
        );
      }

      if (response.statusCode == 503) {
        throw const PaymentApiException(
          'Payment services are unavailable.',
          statusCode: 503,
        );
      }

      if (response.statusCode == 429) {
        throw const PaymentApiException(
          'Too many requests. Please try again later.',
          statusCode: 429,
        );
      }

      if (response.statusCode != 200) {
        throw PaymentApiException(
          'Payment request could not be completed.',
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
        throw const PaymentApiException('Invalid payment server response.');
      }

      return decoded;
    } on PaymentApiException {
      rethrow;
    } on TimeoutException {
      throw const PaymentApiException(
        'Request timed out. Refresh your payment records '
        'before retrying with the same request ID.',
      );
    } on FirebaseAuthException {
      throw const PaymentApiException('Unable to authenticate your session.');
    } on FormatException {
      throw const PaymentApiException('Invalid payment server response.');
    } catch (_) {
      throw const PaymentApiException(
        'Unable to complete the payment request. '
        'Refresh your records before retrying.',
      );
    }
  }

  Future<Map<String, dynamic>> getConfig() {
    return _request(method: 'GET', path: '/payments/config');
  }

  Future<Map<String, dynamic>> createBill({
    required String bookingId,
    required String requestId,
    required int amountCentavos,
    required PaymentType type,
    required DateTime dueAt,
    String billingPeriod = '',
  }) async {
    _validateId(bookingId);
    _validateId(requestId);

    if (amountCentavos <= 0 || amountCentavos > 100000000) {
      throw const PaymentApiException('Invalid billing amount.');
    }

    if (type == PaymentType.unknown) {
      throw const PaymentApiException('Invalid payment type.');
    }

    final validPeriod = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

    if ((type == PaymentType.monthlyRent || billingPeriod.isNotEmpty) &&
        !validPeriod.hasMatch(billingPeriod)) {
      throw const PaymentApiException('Invalid billing period.');
    }

    if (!dueAt.isAfter(DateTime.now())) {
      throw const PaymentApiException('Please select a future due date.');
    }

    final utc = dueAt.toUtc();

    final normalizedDate = DateTime.fromMillisecondsSinceEpoch(
      utc.millisecondsSinceEpoch,
      isUtc: true,
    );

    final result = await _request(
      method: 'POST',
      path: '/payments/bills',
      body: {
        'bookingId': bookingId,
        'requestId': requestId,
        'amountCentavos': amountCentavos,
        'type': type.name,
        'billingPeriod': billingPeriod,
        'dueAt': normalizedDate.toIso8601String(),
      },
    );

    final paymentId = result['paymentId'];

    if (paymentId is! String) {
      throw const PaymentApiException('Invalid billing response.');
    }

    _validateId(paymentId);

    return result;
  }

  Future<Map<String, dynamic>> submitPayment({
    required String paymentId,
    required String requestId,
    required PaymentMethod method,
    String referenceNumber = '',
  }) async {
    _validateId(paymentId);
    _validateId(requestId);

    if (method == PaymentMethod.unknown) {
      throw const PaymentApiException('Please select a payment method.');
    }

    final reference = referenceNumber.trim();

    if (method == PaymentMethod.cash) {
      if (reference.isNotEmpty) {
        throw const PaymentApiException(
          'Cash payments do not require a reference.',
        );
      }
    } else {
      if (reference.length < 4 ||
          reference.length > 150 ||
          !RegExp(r'^[A-Za-z0-9 -]+$').hasMatch(reference) ||
          reference.replaceAll(RegExp(r'[ -]'), '').length < 4) {
        throw const PaymentApiException('Enter a valid payment reference.');
      }
    }

    final result = await _request(
      method: 'POST',
      path: '/payments/$paymentId/submit',
      body: {
        'requestId': requestId,
        'method': method.name,
        'referenceNumber': reference,
      },
    );

    if (result['paymentId'] != paymentId) {
      throw const PaymentApiException('Payment response mismatch.');
    }

    return result;
  }

  Future<Timestamp> getSubmissionVersion({required String paymentId}) async {
    _validateId(paymentId);

    if (!enabled) {
      throw const PaymentApiException('Payment services are disabled.');
    }

    final userId = _auth.currentUser?.uid;

    if (userId == null) {
      throw const PaymentApiException('Authentication required.');
    }

    final snapshot = await FirebaseFirestore.instance
        .collection('payments')
        .doc(paymentId)
        .get(const GetOptions(source: Source.server));

    if (_auth.currentUser?.uid != userId) {
      throw const PaymentApiException('Your session has changed.');
    }

    final data = snapshot.data();

    if (data == null ||
        data['ownerId'] != userId ||
        data['status'] != 'submitted' ||
        data['submittedAt'] is! Timestamp) {
      throw const PaymentApiException('Payment submission is unavailable.');
    }

    return data['submittedAt'] as Timestamp;
  }

  Map<String, dynamic> _serializeTimestamp(Timestamp timestamp) {
    return {'seconds': timestamp.seconds, 'nanoseconds': timestamp.nanoseconds};
  }

  Future<Map<String, dynamic>> verifyPayment({
    required String paymentId,
    required String requestId,
    required Timestamp expectedSubmittedAt,
  }) async {
    _validateId(paymentId);
    _validateId(requestId);

    final result = await _request(
      method: 'POST',
      path: '/payments/$paymentId/verify',
      body: {
        'requestId': requestId,
        'expectedSubmittedAt': _serializeTimestamp(expectedSubmittedAt),
      },
    );

    if (result['paymentId'] != paymentId ||
        result['status'] != 'verified' ||
        result['receiptId'] is! String) {
      throw const PaymentApiException('Invalid verification response.');
    }

    _validateId(result['receiptId'] as String);

    return result;
  }

  Future<Map<String, dynamic>> rejectPayment({
    required String paymentId,
    required String requestId,
    required Timestamp expectedSubmittedAt,
    required String rejectionReason,
  }) async {
    _validateId(paymentId);
    _validateId(requestId);

    final reason = rejectionReason.trim();

    if (reason.isEmpty || reason.length > 500) {
      throw const PaymentApiException(
        'Enter a rejection reason of up to 500 characters.',
      );
    }

    final result = await _request(
      method: 'POST',
      path: '/payments/$paymentId/reject',
      body: {
        'requestId': requestId,
        'rejectionReason': reason,
        'expectedSubmittedAt': _serializeTimestamp(expectedSubmittedAt),
      },
    );

    if (result['paymentId'] != paymentId) {
      throw const PaymentApiException('Invalid rejection response.');
    }

    return result;
  }

  Future<AppReceipt> getVerifiedReceipt({required String receiptId}) async {
    _validateId(receiptId);

    final result = await _request(method: 'GET', path: '/receipts/$receiptId');

    if (result['integrityVerified'] != true ||
        result['receipt'] is! Map<String, dynamic>) {
      throw const PaymentApiException(
        'Receipt integrity could not be verified.',
      );
    }

    final data = Map<String, dynamic>.from(
      result['receipt'] as Map<String, dynamic>,
    );

    if (data['id'] != receiptId ||
        data['documentType'] != 'paymentAcknowledgment' ||
        data['city'] != 'Oroquieta City') {
      throw const PaymentApiException('Invalid receipt information.');
    }

    final issuedAt = DateTime.tryParse(data['issuedAt']?.toString() ?? '');

    if (issuedAt == null) {
      throw const PaymentApiException('Invalid receipt issue date.');
    }

    data['issuedAt'] = Timestamp.fromDate(issuedAt);

    final receipt = AppReceipt.fromMap(receiptId, data);

    if (!receipt.isValid) {
      throw const PaymentApiException('Invalid receipt record.');
    }

    return receipt;
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
