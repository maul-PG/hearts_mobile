import 'package:intl/intl.dart';
import '../constants/api_constants.dart';

class CurrencyConverter {
  static String format(
    double priceIdr, {
    String currency = 'IDR',
    Map<String, dynamic>? fxRates,
  }) {
    final rates = fxRates != null
        ? fxRates.map((k, v) => MapEntry(k, (v as num).toDouble()))
        : ApiConstants.defaultFxRates;

    final rate = rates[currency] ?? 1.0;
    final convertedAmount = priceIdr * rate;

    switch (currency) {
      case 'USD':
        return NumberFormat.currency(
          symbol: '\$ ',
          decimalDigits: 2,
          locale: 'en_US',
        ).format(convertedAmount);
      case 'GBP':
        return NumberFormat.currency(
          symbol: '£ ',
          decimalDigits: 2,
          locale: 'en_GB',
        ).format(convertedAmount);
      case 'EUR':
        return NumberFormat.currency(
          symbol: '€ ',
          decimalDigits: 2,
          locale: 'de_DE',
        ).format(convertedAmount);
      case 'IDR':
      default:
        return NumberFormat.currency(
          symbol: 'Rp ',
          decimalDigits: 0,
          locale: 'id_ID',
        ).format(priceIdr);
    }
  }
}
