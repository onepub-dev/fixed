import 'dart:math' as math;
import 'package:fixed/fixed.dart';

/// Independent decimal-string oracle for the well-defined subset: valid
/// contiguous placeholder groups, leading optional then required integer
/// digits, required then optional fractional digits. Patterns below require
/// at least one integer digit. Integer groups are allocated from the right
/// by explicit widths; fractions are allocated from the left.
String _reference(BigInt minorUnits, int scale, String pattern) {
  final segments = pattern.split('.');
  final integerPattern = segments[0].split(',');
  final fractionPattern = segments.length == 2
      ? segments[1].split(',')
      : <String>[];
  final divisor = BigInt.from(10).pow(scale);
  final magnitude = minorUnits.abs();
  final integerDigits = (magnitude ~/ divisor).toString();
  final integerMinimum = '0'.allMatches(segments[0]).length;
  final integer = integerDigits.padLeft(integerMinimum, '0');
  var groupedInteger = integer;
  if (integerPattern.length > 1) {
    final widths = integerPattern.map((group) => group.length).toList();
    final repeat = widths[widths.length == 2 ? 1 : widths.length - 2];
    var end = integer.length;
    final groups = <String>[];
    for (final width in widths.skip(1).toList().reversed) {
      if (end == 0) {
        break;
      }
      final begin = math.max(0, end - width);
      groups.add(integer.substring(begin, end));
      end = begin;
    }
    if (end > 0) {
      final begin = math.max(0, end - math.max(widths[0], repeat)).toInt();
      groups.add(integer.substring(begin, end));
      end = begin;
    }
    while (end > 0) {
      final begin = math.max(0, end - repeat);
      groups.add(integer.substring(begin, end));
      end = begin;
    }
    groupedInteger = groups.reversed.join(',');
  }
  final fractionalDigits = scale == 0
      ? ''
      : (magnitude % divisor).toString().padLeft(scale, '0');
  final fractionMinimum = '0'.allMatches(fractionPattern.join()).length;
  final fractionCapacity = fractionPattern.join().length;
  final renderedLength = math.min(
    fractionCapacity,
    math.max(scale, fractionMinimum),
  );
  final fraction = fractionalDigits
      .padRight(renderedLength, '0')
      .substring(0, renderedLength);
  var offset = 0;
  final groupedFraction = <String>[];
  for (final group in fractionPattern) {
    if (offset == fraction.length) {
      break;
    }
    final end = math.min(offset + group.length, fraction.length);
    groupedFraction.add(fraction.substring(offset, end));
    offset = end;
  }
  return '${minorUnits.isNegative ? '-' : ''}$groupedInteger'
      '${groupedFraction.isEmpty ? '' : '.${groupedFraction.join(',')}'}';
}

/// Execute every fixture on the real Fixed API and compare exact strings.
int checkFormatterVariations() {
  const integers = [
    '0',
    '0000',
    '###0',
    '##0,000',
    '##,000,000',
    '##,##0,000',
    '0,00,000',
    '#,##0',
    '##,##,##0',
    '###,##,##0',
    '0,000',
    '00,00,000',
    '000,000',
    '#,###,##,##0',
    '#,##,##,##0',
    '#,####0',
  ];
  const fractions = [
    '',
    '.0',
    '.00',
    '.###',
    '.0##',
    '.00##',
    '.0,00',
    '.000,000',
    '.0,0#',
    '.00,00,00',
    '.00,##',
    '.000,000,###',
    '.0,00,00',
    '.0,00#',
    '.0000,0,00',
  ];
  // Integers around group boundaries, sub-unit amounts and exact stored
  // zeros. Include amounts with trailing fractional zeros; '#' preserves
  // digits actually present in the Fixed scale.
  const fixtures = [
    ('0', 0),
    ('0', 1),
    ('0', 6),
    ('1', 0),
    ('9', 0),
    ('10', 0),
    ('99', 0),
    ('100', 0),
    ('999', 0),
    ('1000', 0),
    ('1001', 0),
    ('9999', 0),
    ('10000', 0),
    ('99999', 0),
    ('100000', 0),
    ('999999', 0),
    ('1000000', 0),
    ('123456789', 0),
    ('123456789012345678901234567890', 0),
    ('1', 2),
    ('10', 2),
    ('100', 2),
    ('120', 2),
    ('129', 2),
    ('1234567', 6),
    ('999999', 6),
    ('1000000', 6),
    ('1000001', 6),
    ('123456789012345678901234567891', 8),
    ('10020000000000000000000000000000000000000000000001', 30),
  ];
  var checks = 0;
  for (final (digits, scale) in fixtures) {
    final units = BigInt.parse(digits);
    final signs = units == BigInt.zero ? [units] : [units, -units];
    for (final signed in signs) {
      final fixed = Fixed.fromBigInt(signed, decimalDigits: scale);
      for (final major in integers) {
        for (final minor in fractions) {
          final pattern = '$major$minor';
          final expected = _reference(signed, scale, pattern);
          for (final invert in [false, true]) {
            String separators(String value) => invert
                ? value.replaceAllMapped(
                    RegExp('[.,]'),
                    (match) => match[0] == '.' ? ',' : '.',
                  )
                : value;
            final actual = fixed.format(
              separators(pattern),
              invertSeparator: invert,
            );
            final want = separators(expected);
            if (actual != want) {
              throw StateError(
                '$signed scale=$scale pattern=${separators(pattern)} '
                'expected "$want", actual "$actual"',
              );
            }
            // Formatting truncates excess fractional digits; parsed output
            // must equal that exact numeric amount, not a rounded double.
            final capacity =
                '#'.allMatches(minor).length + '0'.allMatches(minor).length;
            final removed = math.max(0, scale - capacity);
            final truncated = Fixed.fromBigInt(
              signed ~/ BigInt.from(10).pow(removed),
              decimalDigits: scale - removed,
            );
            final parsed = Fixed.parse(actual, invertSeparator: invert);
            if (parsed != truncated) {
              throw StateError(
                'Round trip mismatch for $signed scale=$scale '
                'pattern=${separators(pattern)}, formatted=$actual',
              );
            }
            checks++;
          }
        }
      }
    }
  }

  // Optional-only whole digits for nonzero integer components, plus
  // mixed fractional placeholders at several documented scales.
  for (final amount in [
    '1',
    '-1',
    '123456789',
    '-123456789.50',
    '123.123456',
  ]) {
    final value = Fixed.parse(amount);
    for (final pattern in [
      '#',
      '####',
      '#,###',
      '##,###',
      '##,##,###',
      '#.##',
      '##,##,###.000,000',
      '#,###.00##',
    ]) {
      final expected = _reference(
        value.minorUnits,
        value.decimalDigits,
        pattern,
      );
      for (final invert in [false, true]) {
        String separators(String v) => invert
            ? v.replaceAllMapped(RegExp('[.,]'), (m) => m[0] == '.' ? ',' : '.')
            : v;
        final actual = value.format(
          separators(pattern),
          invertSeparator: invert,
        );
        if (actual != separators(expected)) {
          throw StateError('Optional integer mismatch: $amount $pattern');
        }
        checks++;
      }
    }
  }

  // High precision and huge BigInts exercise exact decimal strings, not
  // floating-point conversion, without making the matrix expensive.
  for (final scale in [100, 1000]) {
    final units = BigInt.parse('1234567890' * 150);
    final patterns = [
      '##,##,##0.${'0' * scale}',
      '0.${'0' * (scale ~/ 2)},${'0' * (scale ~/ 2)}',
      '0.${'#' * (scale - 1)}',
    ];
    for (final signed in [units, -units, BigInt.zero, BigInt.one]) {
      final fixed = Fixed.fromBigInt(signed, decimalDigits: scale);
      for (final pattern in patterns) {
        final actual = fixed.format(pattern);
        final want = _reference(signed, scale, pattern);
        if (actual != want) {
          throw StateError('High precision formatter mismatch: scale=$scale');
        }
        for (final invert in [false, true]) {
          String separators(String value) => invert
              ? value.replaceAllMapped(
                  RegExp('[.,]'),
                  (m) => m[0] == '.' ? ',' : '.',
                )
              : value;
          final actual = fixed.format(
            separators(pattern),
            invertSeparator: invert,
          );
          if (actual != separators(want)) {
            throw StateError(
              'High precision inverted formatter mismatch: scale=$scale',
            );
          }
          checks++;
        }
      }
    }
  }
  return checks;
}
