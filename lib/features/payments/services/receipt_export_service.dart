import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../models/app_receipt.dart';
import 'payment_api.dart';
import 'receipt_pdf_service.dart';

enum ReceiptExportAction { download, share, print }

class ReceiptExportService {
  final _api = PaymentApi();
  final _db = FirebaseFirestore.instance;

  bool _busy = false;

  bool get isBusy => _busy;

  Future<void> _validateAccess({
    required String currentUserId,
    required String role,
  }) async {
    if (!PaymentApi.enabled ||
        currentUserId.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != currentUserId) {
      throw StateError('Receipt access unavailable.');
    }

    if (role != 'owner' && role != 'renter') {
      throw StateError('Unsupported receipt role.');
    }

    final snapshot = await _db
        .collection('users')
        .doc(currentUserId)
        .get(const GetOptions(source: Source.server));

    final profile = snapshot.data();

    if (profile == null ||
        profile['role'] != role ||
        profile['isSuspended'] != false ||
        FirebaseAuth.instance.currentUser?.uid != currentUserId) {
      throw StateError('Receipt access denied.');
    }

    if (role == 'owner' && profile['isVerified'] != true) {
      throw StateError('Owner verification required.');
    }
  }

  Future<AppReceipt> _getReceipt({
    required String receiptId,
    required String currentUserId,
    required String role,
  }) async {
    await _validateAccess(currentUserId: currentUserId, role: role);

    final config = await _api.getConfig();

    if (config['enabled'] != true ||
        config['digitalReceiptsEnabled'] != true ||
        config['city'] != 'Oroquieta City' ||
        config['currency'] != 'PHP') {
      throw StateError('Digital receipts are unavailable.');
    }

    final receipt = await _api.getVerifiedReceipt(receiptId: receiptId);

    if (!receipt.isValid ||
        receipt.id != receiptId ||
        receipt.city != 'Oroquieta City' ||
        receipt.currency != 'PHP') {
      throw StateError('Receipt integrity validation failed.');
    }

    final participant = role == 'owner'
        ? receipt.ownerId == currentUserId
        : receipt.renterId == currentUserId;

    if (!participant) {
      throw StateError('Receipt access denied.');
    }

    await _validateAccess(currentUserId: currentUserId, role: role);

    return receipt;
  }

  Future<bool> export({
    required String receiptId,
    required String currentUserId,
    required String role,
    required ReceiptExportAction action,
  }) async {
    if (_busy) {
      throw StateError('A receipt export is already in progress.');
    }

    _busy = true;

    try {
      final receipt = await _getReceipt(
        receiptId: receiptId,
        currentUserId: currentUserId,
        role: role,
      );

      final Uint8List bytes = await ReceiptPdfService.generate(
        receipt: receipt,
      );

      if (bytes.isEmpty) {
        throw StateError('PDF generation failed.');
      }

      await _validateAccess(currentUserId: currentUserId, role: role);

      final filename = ReceiptPdfService.fileName(receipt);

      switch (action) {
        case ReceiptExportAction.download:
        case ReceiptExportAction.share:
          return await Printing.sharePdf(bytes: bytes, filename: filename);

        case ReceiptExportAction.print:
          return await Printing.layoutPdf(
            name: filename,
            format: PdfPageFormat.a4,
            dynamicLayout: false,
            onLayout: (_) async {
              await _validateAccess(currentUserId: currentUserId, role: role);

              return bytes;
            },
          );
      }
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _api.dispose();
  }
}
