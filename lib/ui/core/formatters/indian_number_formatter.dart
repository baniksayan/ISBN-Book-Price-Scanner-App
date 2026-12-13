/// Formats numbers and currency values using the Indian numbering system
/// (`1,23,456` / `12,34,567.50`).
abstract final class IndianNumberFormatter {
  /// Formats an integer [value] using Indian grouping (3 digits, then pairs of 2).
  static String formatInt(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final formatted = _groupDigits(digits);
    return negative ? '-$formatted' : formatted;
  }

  /// Formats a numeric [amount] using Indian grouping, trimming `.00` on
  /// whole numbers and keeping up to 2 decimals otherwise.
  static String formatNumber(double amount) {
    final negative = amount < 0;
    final absAmount = amount.abs();
    final isWhole = absAmount == absAmount.roundToDouble();

    if (isWhole) {
      final grouped = _groupDigits(absAmount.round().toString());
      return negative ? '-$grouped' : grouped;
    }

    final fixed = absAmount.toStringAsFixed(2);
    final parts = fixed.split('.');
    final groupedInt = _groupDigits(parts[0]);
    final frac = parts[1].endsWith('0') ? parts[1].substring(0, 1) : parts[1];
    final result = '$groupedInt.$frac';
    return negative ? '-$result' : result;
  }

  /// Formats a currency [amount] with [symbol] (`₹` by default).
  static String formatCurrency(double amount, {String symbol = '₹'}) {
    final negative = amount < 0;
    final formatted = formatNumber(amount.abs());
    return negative ? '-$symbol$formatted' : '$symbol$formatted';
  }

  static String _groupDigits(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    final prefix = digits.substring(0, digits.length - 3);

    final buffer = StringBuffer();
    for (var i = 0; i < prefix.length; i++) {
      final remainingFromEnd = prefix.length - i;
      if (i > 0 && remainingFromEnd.isEven) {
        buffer.write(',');
      }
      buffer.write(prefix[i]);
    }
    buffer
      ..write(',')
      ..write(lastThree);
    return buffer.toString();
  }
}
