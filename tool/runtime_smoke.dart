import 'package:fixed/fixed.dart';

void main() {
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
}

void _check(bool condition, String description) {
  if (!condition) {
    throw StateError('Runtime smoke failed: $description');
  }
}
