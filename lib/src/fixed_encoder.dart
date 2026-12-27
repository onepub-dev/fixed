/* Copyright (C) Brett Sutton - All Rights Reserved
* Released under the MIT license.
* Written by Brett Sutton <bsutton@onepub.dev>, Jan 2022
*/

import 'exceptions.dart';
import 'fixed.dart';

/// Encodes a fixed value based on a pattern.
class FixedEncoder {
  /// the pattern to encode to.
  String pattern;

  /// the decimal separator used in the pattern.
  String decimalSeparator;

  /// the group separator used in the pattern.
  String groupSeparator;

  ///
  FixedEncoder(this.pattern,
      {this.decimalSeparator = '.', this.groupSeparator = ','});

  /// Encodes [amount] using the [pattern] specified in the constructor.
  /// The pattern must contain only the characters '#', '0', ',','.' and
  /// whitespace. The pattern may contain other characters but these will
  /// cause an [IllegalFixedPatternException] to be thrown.
  String encode(Fixed amount) {
    // String formatted;

    final separatorIndex = pattern.indexOf(decimalSeparator);
    final multipleSeparators = decimalSeparator.isEmpty
        ? decimalSeparator.allMatches(pattern).length > 1
        : separatorIndex >= 0 &&
            pattern.indexOf(decimalSeparator,
                    separatorIndex + decimalSeparator.length) >=
                0;

    if (multipleSeparators) {
      throw IllegalFixedPatternException(
          'A format Pattern may contain, at most, a single decimal '
          "separator '$decimalSeparator'");
    }

    // var decimalSeparatorIndex = pattern.indexOf(decimalSeparator);

    // var hasMinor = true;
    // if (decimalSeparatorIndex == -1) {
    //   decimalSeparatorIndex = pattern.length;
    //   hasMinor = false;
    // }

    // final majorPattern = pattern.substring(0, decimalSeparatorIndex);

    // formatted = formatMajorPart(amount, majorPattern);
    // if (hasMinor) {
    //   final minorPattern = pattern.substring(decimalSeparatorIndex + 1);
    //   final minorPart = formatMinorPart(amount, minorPattern);
    //   if (minorPart.isNotEmpty) {
    //     formatted += decimalSeparator
    //      + formatMinorPart(amount, minorPattern);
    //   }
    // }

    // return formatted;
    return _format(amount, pattern, separatorIndex);
  }

  String _format(Fixed amount, String pattern, int decimalSeparatorIndex) {
    var whole = amount.minorUnits.toString();

    /// we will add the -ve when we know where it is to be placed.
    if (whole.startsWith('-')) {
      whole = whole.substring(1);
    }

    if (whole.length < amount.decimalDigits) {
      whole = whole.padLeft(amount.decimalDigits, '0');
    }

    final decimalStart = whole.length - amount.decimalDigits;
    final integerPart = whole.substring(0, decimalStart);
    final decimalPart = whole.substring(decimalStart);

    final hasDecimalPart = decimalSeparatorIndex != -1;

    final integerPatternPart =
        hasDecimalPart ? pattern.substring(0, decimalSeparatorIndex) : pattern;

    // format integer. We build the no. in from right to left
    var integerAmount = '';
    if (integerPatternPart.isNotEmpty) {
      integerAmount =
          _formatIntegerPart(integerPatternPart, integerPart, integerAmount);
    }

    var decimalAmount = '';
    if (hasDecimalPart) {
      decimalAmount = _formatDecimalPart(
          pattern, decimalSeparatorIndex, decimalPart, decimalAmount);
    }

    var result = '';
    if (integerAmount.isNotEmpty) {
      result = integerAmount;
    }
    if (decimalAmount.isNotEmpty) {
      result += decimalSeparator;
    }
    if (decimalAmount.isNotEmpty) {
      result += decimalAmount;
    }

    if (amount.isNegative) {
      if (integerAmount.isEmpty) {
        result = '0$result';
      }
      result = '-$result';
    }

    return result;
  }

  String _formatIntegerPart(
      String integerPatternPart, String integerPart, String integerAmount) {
    var patternIndex = integerPatternPart.length - 1;

    // With no grouping separators, every existing digit is retained. Only
    // the unfilled pattern prefix may contribute required zero padding.
    if (!integerPatternPart.contains(',') &&
        !integerPatternPart.contains('.')) {
      var zeros = 0;
      for (var i = patternIndex - integerPart.length; i >= 0; i--) {
        final code = integerPatternPart.codeUnitAt(i);
        if (code == 0x23) {
          break;
        }
        if (code == 0x30) {
          zeros++;
        }
      }
      final digits = integerPart.padLeft(integerPart.length + zeros, '0');
      return integerAmount.isEmpty ? digits : '$digits$integerAmount';
    }

    // Prepend contiguous digit runs instead of individual digits. Keep the
    // rightmost primary/secondary grouping widths and all explicit groups.
    var result = integerAmount;
    var groupSize = 0;
    var separatorsSeen = 0;
    var groupSeparatorChar = '';
    var digitsInGroup = 0;
    var end = integerPart.length;

    while (end > 0) {
      while (patternIndex >= 0 &&
          _isSeparator(integerPatternPart, patternIndex)) {
        groupSeparatorChar = integerPatternPart[patternIndex--];
        if (separatorsSeen < 2 && digitsInGroup > 0) {
          groupSize = digitsInGroup;
          separatorsSeen++;
        }
        digitsInGroup = 0;
        result = groupSeparatorChar + result;
      }

      if (patternIndex < 0) {
        if (groupSize == 0) {
          result = integerPart.substring(0, end) + result;
          end = 0;
          break;
        }
        if (digitsInGroup >= groupSize) {
          result = groupSeparatorChar + result;
          digitsInGroup = 0;
        }
        final available = groupSize - digitsInGroup;
        final count = available < end ? available : end;
        result = integerPart.substring(end - count, end) + result;
        end -= count;
        digitsInGroup += count;
        patternIndex -= count;
      } else {
        final previous = patternIndex;
        while (patternIndex >= 0 &&
            previous - patternIndex < end &&
            !_isSeparator(integerPatternPart, patternIndex)) {
          patternIndex--;
        }
        final count = previous - patternIndex;
        result = integerPart.substring(end - count, end) + result;
        end -= count;
        digitsInGroup += count;
      }
    }

    // Any unfilled prefix still follows the existing zero-padding rules.
    // Locate the first required zero once rather than slicing at every group.
    final firstZero = integerPatternPart.indexOf('0');
    var exitLoop = false;
    for (; patternIndex >= 0 && !exitLoop; patternIndex--) {
      final patternChar = integerPatternPart[patternIndex];
      switch (patternChar) {
        case '0':
          result = '0$result';
        case '#':
          exitLoop = true;
        case '.':
        case ',':
          if (firstZero >= 0 && firstZero < patternIndex) {
            result = patternChar + result;
          } else {
            exitLoop = true;
          }
      }
    }
    return result;
  }

  bool _isSeparator(String pattern, int index) {
    final code = pattern.codeUnitAt(index);
    return code == 0x2c || code == 0x2e;
  }

  String _formatDecimalPart(String pattern, int decimalSeparatorIndex,
      String decimalPart, String decimalAmount) {
    final decimalPatternPart = pattern.substring(decimalSeparatorIndex + 1);
    // Emit contiguous fraction runs and required zero runs in one write.
    // The formatter still truncates digits beyond the pattern.
    final output = StringBuffer(decimalAmount);
    var decimalPatternIndex = 0;
    var decimalIndex = 0;
    while (decimalIndex < decimalPart.length &&
        decimalPatternIndex < decimalPatternPart.length) {
      final start = decimalIndex;
      while (decimalIndex < decimalPart.length &&
          decimalPatternIndex < decimalPatternPart.length) {
        final code = decimalPatternPart.codeUnitAt(decimalPatternIndex);
        if (code != 0x30 && code != 0x23) {
          break;
        }
        decimalIndex++;
        decimalPatternIndex++;
      }
      if (decimalIndex > start) {
        output.write(decimalPart.substring(start, decimalIndex));
      }
      if (decimalIndex < decimalPart.length &&
          decimalPatternIndex < decimalPatternPart.length) {
        if (_isSeparator(decimalPatternPart, decimalPatternIndex)) {
          output.write(decimalPatternPart[decimalPatternIndex]);
        } else {
          // Preserve handling of unsupported pattern characters.
          decimalIndex++;
        }
        decimalPatternIndex++;
      }
    }

    while (decimalPatternIndex < decimalPatternPart.length) {
      final code = decimalPatternPart.codeUnitAt(decimalPatternIndex);
      if (code == 0x23) {
        break;
      }
      if (code == 0x30) {
        final start = decimalPatternIndex++;
        while (decimalPatternIndex < decimalPatternPart.length &&
            decimalPatternPart.codeUnitAt(decimalPatternIndex) == 0x30) {
          decimalPatternIndex++;
        }
        output.write('0' * (decimalPatternIndex - start));
      } else if (_isSeparator(decimalPatternPart, decimalPatternIndex)) {
        final next = decimalPatternIndex + 1;
        if (next >= decimalPatternPart.length ||
            decimalPatternPart.codeUnitAt(next) != 0x30) {
          break;
        }
        output.write(decimalPatternPart[decimalPatternIndex++]);
      } else {
        decimalPatternIndex++;
      }
    }
    return output.toString();
  }

  /// Just extract the number specific format chacters leaving out
  /// currency and symbols
  /// MinorUnits use trailing zeros, MajorUnits use leading zeros.
  String getMoneyPattern(String pattern) {
    var foundMoney = false;
    var inMoney = false;
    var moneyPattern = '';
    for (var i = 0; i < pattern.length; i++) {
      final char = pattern[i];
      switch (char) {
        case '#':
          inMoney = true;
          foundMoney = true;

          isMoneyAllowed(inMoney: inMoney, foundMoney: foundMoney, pos: i);
          moneyPattern += '#';
        case '0':
          isMoneyAllowed(inMoney: inMoney, foundMoney: foundMoney, pos: i);
          moneyPattern += '0';
          inMoney = true;
          foundMoney = true;
        case ',':
          isMoneyAllowed(inMoney: inMoney, foundMoney: foundMoney, pos: i);
          moneyPattern += ',';
          inMoney = true;
          foundMoney = true;

        case '.':
          isMoneyAllowed(inMoney: inMoney, foundMoney: foundMoney, pos: i);
          moneyPattern += '.';
          inMoney = true;
          foundMoney = true;

        case ' ':
          inMoney = false;
        default:
          throw IllegalFixedPatternException(
              "The pattern contains an unknown character: '$char'");
      }
    }
    return moneyPattern;
  }

  /// counts the no. of # and 0s in the pattern before the decimal seperator.
  int countMajorPatternDigits(String pattern, String decimalSeparator) {
    var count = 0;
    for (var i = 0; i < pattern.length; i++) {
      final char = pattern[i];
      if (char == decimalSeparator) {
        break;
      }

      if (char == '#' || char == '0') {
        count++;
      }
    }
    return count;
  }

  /// counts the no. of # and 0s in the pattern before the decimal separator.
  int countMinorPatternDigits(String pattern, String decimalSeparator) {
    var count = 0;
    var foundDecimalSeparator = false;

    for (var i = 0; i < pattern.length; i++) {
      final char = pattern[i];
      if (char == decimalSeparator) {
        foundDecimalSeparator = true;
      }

      if (!foundDecimalSeparator) {
        continue;
      }

      if (char == '#' || char == '0') {
        count++;
      }
    }
    return count;
  }

  ///
  void isMoneyAllowed(
      {required bool inMoney, required bool foundMoney, required int pos}) {
    if (!inMoney && foundMoney) {
      throw IllegalFixedPatternException('Found a 0 at location $pos. '
          'All money characters (0#,.)must be contiguous');
    }
  }

  ///
  String compressMoney(String majorPattern) =>
      majorPattern.replaceAll(RegExp(r'[#|0|,|\.]+'), '#');

  /// Check that Zeros are only at the end of the pattern unless
  /// we have group separators as there
  /// can then be a zero at the end of each segment.
  void checkZeros(String moneyPattern, String groupSeparator,
      {required bool minor}) {
    if (!moneyPattern.contains('0')) {
      return;
    }

    final illegalPattern = IllegalFixedPatternException(
        '''The '0' pattern characters must only be at the end of the pattern for ${minor ? 'Minor' : 'Major'} Units''');

    // compress zeros so we have only one which should be at the end,
    // unless we have group separators then we can have several 0s e.g. 0,0,0
    final comppressedMoneyPattern = moneyPattern.replaceAll(RegExp('0+'), '0');

    // last char must be a zero (i.e. group separater not allowed here)
    if (comppressedMoneyPattern[comppressedMoneyPattern.length - 1] != '0') {
      throw illegalPattern;
    }

    // check that zeros are the trailing character.
    // if the pattern has group separators then there can be more than one 0.
    var zerosEnded = false;
    final len = comppressedMoneyPattern.length - 1;
    for (var i = len; i > 0; i--) {
      final char = comppressedMoneyPattern[i];
      var isValid = char == '0';

      // when looking at the intial zeros a group separator
      // is consider  valid.
      if (!zerosEnded) {
        isValid &= char == groupSeparator;
      }

      if (isValid && zerosEnded) {
        throw illegalPattern;
      }
      if (!isValid) {
        zerosEnded = true;
      }
    }
  }

  /// move leading zeros to the end of the string.
  String invertZeros(String formatted) {
    var trailingZeros = '';
    var result = '';
    for (var i = 0; i < formatted.length; i++) {
      final char = formatted[i];

      if (char == '0' && result.isEmpty) {
        trailingZeros += '0';
      } else {
        result += char;
      }
    }
    return result + trailingZeros;
  }
}
