import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/app_receipt.dart';

class ReceiptPdfService {
  ReceiptPdfService._();

  static const _forest = PdfColor.fromInt(0xFF102E25);
  static const _gold = PdfColor.fromInt(0xFFC6A15B);
  static const _ivory = PdfColor.fromInt(0xFFF5F1E8);
  static const _muted = PdfColor.fromInt(0xFF63766C);
  static const _border = PdfColor.fromInt(0xFFD8DED9);
  static const _white = PdfColors.white;

  static String _money(int centavos) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: 'PHP ',
      decimalDigits: 2,
    ).format(centavos / 100);
  }

  static String _date(DateTime? value) {
    if (value == null) {
      throw StateError('Receipt issue date is missing.');
    }

    final time = value.toUtc().add(const Duration(hours: 8));

    return '${DateFormat('MMMM d, yyyy - h:mm a').format(time)} PHT';
  }

  static String fileName(AppReceipt receipt) {
    final safeNumber = receipt.receiptNumber.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'VRent_Receipt_$safeNumber.pdf';
  }

  static void _validate(AppReceipt receipt) {
    if (!receipt.isValid ||
        receipt.city != 'Oroquieta City' ||
        receipt.currency != 'PHP' ||
        receipt.amountCentavos <= 0 ||
        receipt.issuedAt == null ||
        receipt.issuedBy != receipt.ownerId) {
      throw StateError('Invalid payment acknowledgment.');
    }
  }

  static pw.Widget _heading(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 22, bottom: 12),
      child: pw.Text(
        title.toUpperCase(),
        style: pw.TextStyle(
          color: _forest,
          fontSize: 10,
          letterSpacing: 1.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _detail(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              label,
              style: const pw.TextStyle(color: _muted, fontSize: 10),
            ),
          ),

          pw.SizedBox(width: 12),

          pw.Expanded(
            flex: 3,
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                color: _forest,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _header() {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(24),
      color: _forest,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'VRent.',
            style: pw.TextStyle(
              color: _gold,
              fontSize: 34,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 6),

          pw.Text(
            'BOARDING HOUSE & ROOM RENTAL',
            style: const pw.TextStyle(
              color: _white,
              fontSize: 9,
              letterSpacing: 1.8,
            ),
          ),

          pw.SizedBox(height: 20),

          pw.Container(width: 45, height: 2, color: _gold),

          pw.SizedBox(height: 16),

          pw.Text(
            'Payment Acknowledgment',
            style: pw.TextStyle(
              color: _white,
              fontSize: 21,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'Oroquieta City, Misamis Occidental',
            style: const pw.TextStyle(color: _ivory, fontSize: 10),
          ),
        ],
      ),
    );
  }

  static pw.Widget _amountCard(AppReceipt receipt) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(22),
      decoration: pw.BoxDecoration(
        color: _ivory,
        border: pw.Border.all(color: _gold, width: 0.8),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            'ACKNOWLEDGED PAYMENT',
            style: pw.TextStyle(
              color: _muted,
              fontSize: 9,
              letterSpacing: 1.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 12),

          pw.Text(
            _money(receipt.amountCentavos),
            style: pw.TextStyle(
              color: _forest,
              fontSize: 30,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 10),

          pw.Text(
            'CONFIRMED BY PROPERTY OWNER',
            style: pw.TextStyle(
              color: _forest,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _disclaimer() {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _ivory,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'IMPORTANT INFORMATION',
            style: pw.TextStyle(
              color: _forest,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'This document acknowledges a manual '
            'payment recorded in VRent and confirmed '
            'by the property owner. It is not '
            'independent proof of a bank transfer, '
            'payment gateway settlement, or a '
            'BIR tax invoice.',
            style: const pw.TextStyle(
              color: _muted,
              fontSize: 9,
              lineSpacing: 3,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'For record validation, refer to the '
            'original receipt inside the VRent app.',
            style: const pw.TextStyle(
              color: _muted,
              fontSize: 9,
              lineSpacing: 3,
            ),
          ),
        ],
      ),
    );
  }

  static Future<Uint8List> generate({
    required AppReceipt receipt,
    pw.Font? regularFont,
    pw.Font? boldFont,
  }) async {
    _validate(receipt);

    final document = pw.Document(
      title: 'VRent Payment Acknowledgment',
      author: 'VRent',
      creator: 'VRent',
      subject: 'Rental payment acknowledgment',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),

        theme: pw.ThemeData.withFont(
          base: regularFont ?? pw.Font.helvetica(),
          bold: boldFont ?? pw.Font.helveticaBold(),
        ),

        footer: (context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 16),
            padding: const pw.EdgeInsets.only(top: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: _border, width: 0.5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'VRent | Oroquieta City, Philippines',
                  style: const pw.TextStyle(color: _muted, fontSize: 8),
                ),

                pw.Text(
                  '${context.pageNumber} / '
                  '${context.pagesCount}',
                  style: const pw.TextStyle(color: _muted, fontSize: 8),
                ),
              ],
            ),
          );
        },

        build: (context) => [
          _header(),

          pw.SizedBox(height: 20),

          _amountCard(receipt),

          _heading('Receipt information'),

          _detail('Receipt number', receipt.receiptNumber),

          _detail('Date issued', _date(receipt.issuedAt)),

          _detail('Payment ID', receipt.paymentId),

          _detail('Booking ID', receipt.bookingId),

          _heading('Renter and property'),

          _detail('Renter', receipt.renterName),

          _detail('Property owner', receipt.ownerName),

          _detail('Property', receipt.propertyTitle),

          _detail('Property address', receipt.propertyAddress),

          _detail('City', receipt.city),

          _heading('Transaction information'),

          _detail('Payment type', receipt.paymentType.label),

          _detail('Payment method', receipt.paymentMethod.label),

          if (receipt.billingPeriod.isNotEmpty)
            _detail('Billing period', receipt.billingPeriod),

          _detail(
            'Reference number',
            receipt.referenceNumber.isEmpty
                ? 'Not applicable'
                : receipt.referenceNumber,
          ),

          _detail('Currency', receipt.currency),

          _detail('Amount acknowledged', _money(receipt.amountCentavos)),

          pw.SizedBox(height: 24),

          _disclaimer(),

          pw.SizedBox(height: 20),

          pw.Center(
            child: pw.Text(
              'Thank you for using VRent.',
              style: pw.TextStyle(
                color: _forest,
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    return document.save();
  }
}
