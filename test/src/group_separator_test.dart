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

  test('leading zeros continue past a group separator', () {
    expect(format('5', '0,000'), '0,005');
    expect(format('1234', '000,000'), '001,234');
  });

  test('group separators in the decimal pattern do not replace digits', () {
    expect(format('0.123', '0.0,00'), '0.1,23');
  });
}
