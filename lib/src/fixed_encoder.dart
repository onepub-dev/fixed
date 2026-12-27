/* Copyright (C) Brett Sutton - All Rights Reserved
* Released under the MIT license.
* Written by Brett Sutton <bsutton@onepub.dev>, Jan 2022
*/

import 'exceptions.dart';
import 'fixed.dart';

/// Formats the numeric portion of a pattern using exact decimal digits.
class FixedEncoder {
  /// The pattern uses a decimal point and grouping commas.
  final String pattern;

  /// Text inserted between the integer and fraction.
  final String decimalSeparator;

  /// Text inserted between groups, including fractional groups.
  final String groupSeparator;

  /// Output separators are independent of the pattern syntax.
  const FixedEncoder(this.pattern,
      {this.decimalSeparator = '.', this.groupSeparator = ','});

  /// Applies the pattern without converting to floating point or rounding.
  String encode(Fixed amount) {
    final point = pattern.indexOf('.');
    final integer = point < 0 ? pattern : pattern.substring(0, point);
    final fraction = point < 0 ? '' : pattern.substring(point + 1);
    if (integer.isEmpty && fraction.isEmpty) {
      throw IllegalFixedPatternException('Expected a digit placeholder');
    }
    final major = _scan(integer, fractional: false);
    final minor = _scan(fraction, fractional: true);
    final units = amount.minorUnits.abs().toString();
    final split = units.length - amount.decimalDigits;
    final whole = split <= 0 ? '0' : units.substring(0, split);
    final output = StringBuffer();
    if (amount.isNegative) {
      output.write('-');
    }
    _writeInteger(output, whole.padLeft(major.requiredDigits, '0'), integer);

    if (minor.capacity > 0) {
      final length = amount.decimalDigits < minor.capacity
          ? amount.decimalDigits
          : minor.capacity;
      // Read only the visible prefix, even for very large scales.
      final String digits;
      if (split >= 0) {
        digits = units.substring(split, split + length);
      } else if (-split >= length) {
        digits = '0' * length;
      } else {
        digits = ('0' * -split) + units.substring(0, length + split);
      }
      var end = length;
      while (end > minor.requiredDigits && digits.codeUnitAt(end - 1) == 48) {
        end--;
      }
      if (end > 0 || minor.requiredDigits > 0) {
        output.write(decimalSeparator);
        _writeFraction(output,
            digits.substring(0, end).padRight(minor.requiredDigits, '0'),
            fraction);
      }
    }
    return output.toString();
  }

  ({int requiredDigits, int capacity}) _scan(String part,
      {required bool fractional}) {
    var requiredDigits = 0;
    var capacity = 0;
    var optional = false;
    for (var i = 0; i < part.length; i++) {
      switch (part[i]) {
        case '0':
          if (fractional && optional) {
            throw IllegalFixedPatternException('Required digit after # in fraction');
          }
          requiredDigits++;
          capacity++;
        case '#':
          if (!fractional && requiredDigits > 0) {
            throw IllegalFixedPatternException('Optional digit after 0 in integer');
          }
          optional = true;
          capacity++;
        case ',':
          if (i == 0 || i == part.length - 1 || part[i - 1] == ',') {
            throw IllegalFixedPatternException('Empty group in $pattern');
          }
        default:
          throw IllegalFixedPatternException('Invalid digit pattern $pattern');
      }
    }
    return (requiredDigits: requiredDigits, capacity: capacity);
  }

  void _writeInteger(StringBuffer output, String digits, String part) {
    // UTS #35 determines both widths from the two rightmost separators.
    final last = part.lastIndexOf(',');
    final primary = part.length - last - 1;
    if (last < 0 || digits.length <= primary) {
      output.write(digits);
      return;
    }
    final previous = part.lastIndexOf(',', last - 1);
    final repeat = previous < 0 ? primary : last - previous - 1;
    final boundary = digits.length - primary;
    final first = (boundary - 1) % repeat + 1;
    output.write(digits.substring(0, first));
    for (var i = first; i < boundary; i += repeat) {
      output
        ..write(groupSeparator)
        ..write(digits.substring(i, i + repeat));
    }
    output
      ..write(groupSeparator)
      ..write(digits.substring(boundary));
  }

  void _writeFraction(StringBuffer output, String digits, String part) {
    // Fractional groups are explicit, starting at the decimal point.
    var start = 0;
    var offset = 0;
    while (start < digits.length) {
      final comma = part.indexOf(',', offset);
      final end = comma < 0 ? digits.length : start + comma - offset;
      if (end >= digits.length) {
        output.write(digits.substring(start));
        return;
      }
      output
        ..write(digits.substring(start, end))
        ..write(groupSeparator);
      start = end;
      offset = comma + 1;
    }
  }
}
