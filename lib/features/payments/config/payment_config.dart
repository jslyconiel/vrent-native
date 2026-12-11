class PaymentConfig {
  PaymentConfig._();

  static const bool enabled = false;

  static const bool manualPaymentsEnabled = false;

  static const bool onlinePaymentsEnabled = false;

  static const bool digitalReceiptsEnabled = false;

  static const String paymentCollection = 'payments';

  static const String receiptCollection = 'receipts';

  static const String supportedCity = 'Oroquieta City';

  static const String currency = 'PHP';

  static const int initialLimit = 50;

  static const int maximumLimit = 200;

  static const int maximumReferenceLength = 150;

  static const int maximumRejectionReasonLength = 500;
}
