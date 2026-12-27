import 'package:fixed/fixed.dart';

import 'formatter_variation_matrix.dart';

void main() {
  _check(checkFormatterVariations() > 18000, 'formatter variation matrix');
  const javascript = identical(1, 1.0);
  const max = javascript ? '9007199254740992' : '9223372036854775807';
  const min = javascript ? '-9007199254740992' : '-1';
  _check(Fixed.maxInt.toString() == max, 'maxInt');
  _check(Fixed.minInt.toString() == min, 'minInt');

  final units = BigInt.parse('123456789012345678901234567891');
  final value = Fixed.fromBigInt(units);
  final cent = Fixed.fromInt(1);
  _check(value.minorUnits == units, 'BigInt construction');
  _check((value + cent).minorUnits == units + BigInt.one, 'BigInt addition');
  _check(Fixed.parse(value.toString()).minorUnits == units, 'round trip');

  // Exercise formatting via actual native, JavaScript and WebAssembly
  // compilation, and with the supported minimum SDK consumer.
  for (final (amount, pattern, invert, expected) in [
    ('12345678', '#,##,##0', false, '1,23,45,678'),
    ('123456789012', '#,##,###,####', false, '12,345,678,9012'),
    ('123456789', '#,###', false, '123,456,789'),
    ('123456789', '##,###', false, '123,456,789'),
    ('123456789', '##,##,###', false, '12,34,56,789'),
    ('1234567890', '##,##,###', false, '1,23,45,67,890'),
    (
      '123456789012345678901234567890',
      '##,##,###',
      false,
      '1,23,45,67,89,01,23,45,67,89,01,23,45,67,890',
    ),
    ('-123456789.5', '##.##.##0,00', true, '-12.34.56.789,50'),
    ('1234', '00,00,000.00', false, '00,01,234.00'),
    ('-1.123456', '0.00,00,00', false, '-1.12,34,56'),
    ('1.2', '0.0,00', false, '1.2,00'),
    ('1.2', '0.000,000', false, '1.200,000'),
    ('0', '0.000,000', false, '0.000,000'),
    ('-1.2', '0.000,000', false, '-1.200,000'),
    ('1.23456', '0.000,000', false, '1.234,560'),
    ('1.2', '0.0,00,00', false, '1.2,00,00'),
    ('1.2', '0.0,##', false, '1.2'),
    ('1.2', '0.0,0#', false, '1.2,0'),
    ('1.2', '0,000.000', true, '1,200.000'),
  ]) {
    final formatted = Fixed.parse(
      amount,
    ).format(pattern, invertSeparator: invert);
    _check(formatted == expected, 'grouping $amount $pattern: $formatted');
  }
}

void _check(bool condition, String description) {
  if (!condition) {
    throw StateError('Runtime smoke failed: $description');
  }
}
