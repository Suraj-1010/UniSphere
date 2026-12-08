/// Supported student wallet currencies with display metadata.
class CurrencyOption {
  const CurrencyOption({
    required this.code,
    required this.name,
    required this.symbol,
    this.decimalDigits = 2,
  });

  final String code;
  final String name;
  final String symbol;
  final int decimalDigits;

  static const List<CurrencyOption> supported = <CurrencyOption>[
    CurrencyOption(code: 'USD', name: 'US Dollar', symbol: r'$'),
    CurrencyOption(code: 'EUR', name: 'Euro', symbol: '€'),
    CurrencyOption(code: 'GBP', name: 'British Pound', symbol: '£'),
    CurrencyOption(code: 'CAD', name: 'Canadian Dollar', symbol: r'CA$'),
    CurrencyOption(code: 'AUD', name: 'Australian Dollar', symbol: r'A$'),
    CurrencyOption(code: 'INR', name: 'Indian Rupee', symbol: '₹'),
    CurrencyOption(
      code: 'JPY',
      name: 'Japanese Yen',
      symbol: '¥',
      decimalDigits: 0,
    ),
    CurrencyOption(
      code: 'KRW',
      name: 'South Korean Won',
      symbol: '₩',
      decimalDigits: 0,
    ),
    CurrencyOption(code: 'NGN', name: 'Nigerian Naira', symbol: '₦'),
    CurrencyOption(code: 'BRL', name: 'Brazilian Real', symbol: r'R$'),
  ];

  static CurrencyOption fromCode(String code) {
    final String normalized = code.toUpperCase();
    for (final CurrencyOption option in supported) {
      if (option.code == normalized) {
        return option;
      }
    }
    return supported.first;
  }
}
