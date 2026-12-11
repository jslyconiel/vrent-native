import 'package:intl/intl.dart';

class PaymentMoney {
  PaymentMoney._();

  static const String currency = 'PHP';

  static const int maximumAmountCentavos = 100000000;

  static bool isValidAmount(int amountCentavos) {
    return amountCentavos > 0 && amountCentavos <= maximumAmountCentavos;
  }

  static String format(int amountCentavos) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '\u20B1',
      decimalDigits: 2,
    ).format(amountCentavos / 100);
  }

  static int parsePesos(String value) {
    final text = value.trim();

    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) {
      throw const FormatException('Enter a valid peso amount.');
    }

    final parts = text.split('.');

    final pesos = int.parse(parts.first);

    final centavos = parts.length == 2
        ? int.parse(parts[1].padRight(2, '0'))
        : 0;

    final amount = pesos * 100 + centavos;

    if (!isValidAmount(amount)) {
      throw const FormatException(
        'Payment amount is outside the allowed range.',
      );
    }

    return amount;
  }
}
