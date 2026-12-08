import 'package:intl/intl.dart';

import 'package:unisphere/shared/models/currency_option.dart';

/// Formats student wallet and marketplace monetary amounts consistently.
abstract final class CurrencyFormatter {
  static String format(
    double amount, {
    required String currencyCode,
  }) {
    final CurrencyOption option = CurrencyOption.fromCode(currencyCode);
    final NumberFormat formatter = NumberFormat.currency(
      symbol: option.symbol,
      decimalDigits: option.decimalDigits,
    );
    return formatter.format(amount);
  }
}
