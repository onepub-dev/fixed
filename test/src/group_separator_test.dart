import 'package:fixed/fixed.dart';
import 'package:test/test.dart';

void main() {
  String format(String value, String pattern) =>
      Fixed.parse(value).format(pattern);

  test('group separators do not replace digits', () {
    expect(format('1234', '#,###'), '1,234');
    expect(format('1234.5', '#,##0.00'), '1,234.50');
    expect(format('-1000000', '#,##0'), '-1,000,000');
    expect(format('1234567', '#,###'), '1,234,567');
    expect(format('1234567', '##,##,###'), '12,34,567');
    expect(
      Fixed.parse('1234.5').format('#.##0,00', invertSeparator: true),
      '1.234,50',
    );
  });

  test('long values repeat the secondary group, not the primary group', () {
    expect(format('123456789', '##,##,###'), '12,34,56,789');
    expect(format('1234567890', '##,##,###'), '1,23,45,67,890');
    expect(
      format('123456789012345678901234567890', '##,##,###'),
      '1,23,45,67,89,01,23,45,67,89,01,23,45,67,890',
    );
    expect(format('-123456789.5', '##,##,##0.00'), '-12,34,56,789.50');
    expect(format('123456789', '#,###'), '123,456,789');
    expect(format('123456789', '##,###'), '123,456,789');
    expect(format('123456789', '#,##,###'), '12,34,56,789');
    expect(format('123456789012345', '#,###,##,###'), '1,23,45,67,890,12,345');
    expect(format('123456789012345', '0000,##,###'), '12,34,56,7890,12,345');
    expect(format('999', '##,##,###'), '999');
    expect(format('1000', '##,##,###'), '1,000');
    expect(format('100000', '##,##,###'), '1,00,000');
    expect(
      Fixed.parse('-123456789.5').format('##.##.##0,00', invertSeparator: true),
      '-12.34.56.789,50',
    );
  });

  test('leading zeros continue past a group separator', () {
    expect(format('5', '0,000'), '0,005');
    expect(format('1234', '000,000'), '001,234');
    expect(format('5', '00,00,000'), '00,00,005');
    expect(format('1234', '00,00,000.00'), '00,01,234.00');
    expect(format('-1234', '00,00,000.00'), '-00,01,234.00');
    expect(
      Fixed.parse('1234').format('00.00.000,00', invertSeparator: true),
      '00.01.234,00',
    );
  });

  test('group separators in the decimal pattern do not replace digits', () {
    expect(format('0.123', '0.0,00'), '0.1,23');
    expect(format('1.123456', '0.00,00,00'), '1.12,34,56');
    expect(format('-1.123456', '0.00,00,00'), '-1.12,34,56');
    expect(
      Fixed.parse('1.123456').format('0,00.00.00', invertSeparator: true),
      '1,12.34.56',
    );
  });

  test('required fractional zeros continue across group separators', () {
    expect(format('1.2', '0.0,00'), '1.2,00');
    expect(format('1.2', '0.000,000'), '1.200,000');
    expect(format('1', '0.000,000'), '1.000,000');
    expect(format('0', '0.000,000'), '0.000,000');
    expect(format('0.0', '0.000,000'), '0.000,000');
    expect(format('-1.2', '0.000,000'), '-1.200,000');
    expect(format('1.23456', '0.000,000'), '1.234,560');
    expect(format('1.234567', '0.000,000'), '1.234,567');
    expect(format('1.23456789', '0.000,000'), '1.234,567');
    expect(format('1.2', '0.0,00,00'), '1.2,00,00');
    expect(
      Fixed.parse('1.2').format('0,000.000', invertSeparator: true),
      '1,200.000',
    );
    expect(
      Fixed.parse('0').format('0,000.000', invertSeparator: true),
      '0,000.000',
    );
    expect(
      Fixed.parse('-1.2').format('0,000.000', invertSeparator: true),
      '-1,200.000',
    );
  });

  test('optional fractional groups and trailing separators are not padded', () {
    expect(format('1.2', '0.0,##'), '1.2');
    expect(format('1.2', '0.0,0#'), '1.2,0');
    expect(format('1.2', '0.0,#0'), '1.2');
    expect(format('1.2', '0.0,00,##'), '1.2,00');
    expect(format('1.2', '0.0,'), '1.2');
    expect(format('1.234', '0.0,##'), '1.2,34');
    expect(Fixed.parse('1.2').format('0,0.##', invertSeparator: true), '1,2');
  });

  test('grouped fractional padding round-trips the exact numeric amount', () {
    for (final amount in ['0', '1', '1.2', '-1.2', '1.23456', '1.234567']) {
      final original = Fixed.parse(amount);
      final standard = original.format('0.000,000');
      final inverted = original.format('0,000.000', invertSeparator: true);
      expect(Fixed.parse(standard), original, reason: standard);
      expect(
        Fixed.parse(inverted, invertSeparator: true),
        original,
        reason: inverted,
      );
    }
  });
}
