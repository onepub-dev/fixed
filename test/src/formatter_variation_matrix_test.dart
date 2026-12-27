import 'package:fixed/fixed.dart';
import 'package:intl/intl.dart';
import 'package:test/test.dart';

import '../../tool/formatter_variation_matrix.dart';

void main() {
  test(
    'formatter matches independently allocated integer and fractional groups',
    () {
      expect(checkFormatterVariations(), greaterThan(18000));
    },
  );

  test('more than one decimal separator is rejected in both conventions', () {
    final value = Fixed.parse('1234.5');
    expect(
      () => value.format('0.0.0'),
      throwsA(isA<IllegalFixedPatternException>()),
    );
    expect(
      () => value.format('0,0,0', invertSeparator: true),
      throwsA(isA<IllegalFixedPatternException>()),
    );
  });
  test(
    'ordinary and Indian grouping agree with Intl on overlapping patterns',
    () {
      final conventional = NumberFormat.decimalPattern('en_US');
      final indian = NumberFormat.decimalPattern('en_IN');
      for (final n in [
        0,
        1,
        999,
        1000,
        99999,
        100000,
        999999,
        1000000,
        123456789,
        -123456789,
        1234567890,
        -1234567890,
      ]) {
        final value = Fixed.fromInt(n, decimalDigits: 0);
        expect(value.format('#,##0'), conventional.format(n));
        expect(value.format('##,##0'), conventional.format(n));
        expect(value.format('##,##,##0'), indian.format(n));
      }
    },
  );
}
