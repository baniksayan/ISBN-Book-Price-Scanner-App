import 'package:book_store/ui/core/formatters/indian_number_formatter.dart';
import 'package:book_store/ui/core/responsive/device_orientation_policy.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IndianNumberFormatter', () {
    test('formats integers using Indian grouping (lakhs and crores)', () {
      expect(IndianNumberFormatter.formatInt(0), '0');
      expect(IndianNumberFormatter.formatInt(499), '499');
      expect(IndianNumberFormatter.formatInt(1000), '1,000');
      expect(IndianNumberFormatter.formatInt(12345), '12,345');
      expect(IndianNumberFormatter.formatInt(123456), '1,23,456');
      expect(IndianNumberFormatter.formatInt(12345678), '1,23,45,678');
      expect(IndianNumberFormatter.formatInt(-123456), '-1,23,456');
    });

    test('formats currency values cleanly with Indian grouping', () {
      expect(IndianNumberFormatter.formatCurrency(499), '₹499');
      expect(IndianNumberFormatter.formatCurrency(123456), '₹1,23,456');
      expect(IndianNumberFormatter.formatCurrency(123456.5), '₹1,23,456.5');
      expect(IndianNumberFormatter.formatCurrency(123456.75), '₹1,23,456.75');
    });
  });

  group('DeviceOrientationPolicy', () {
    test('locks mobile screens (<600dp) strictly to portraitUp', () {
      expect(DeviceOrientationPolicy.isTabletShortestSide(384), isFalse);
      expect(DeviceOrientationPolicy.isTabletShortestSide(411.4), isFalse);
      expect(DeviceOrientationPolicy.allowedOrientationsForShortestSide(384), [
        DeviceOrientation.portraitUp,
      ]);
    });

    test('allows portrait and landscape on tablet screens (>=600dp)', () {
      expect(DeviceOrientationPolicy.isTabletShortestSide(600), isTrue);
      expect(DeviceOrientationPolicy.isTabletShortestSide(800), isTrue);
      expect(DeviceOrientationPolicy.allowedOrientationsForShortestSide(768), [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    });
  });
}
