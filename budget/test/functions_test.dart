import 'package:flutter_test/flutter_test.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';

void main() {
  group('daysBetween', () {
    test('same day returns 0', () {
      final from = DateTime(2023, 10, 1);
      final to = DateTime(2023, 10, 1);
      expect(daysBetween(from, to), 0);
    });

    test('same day different times returns 0', () {
      final from = DateTime(2023, 10, 1, 10, 0);
      final to = DateTime(2023, 10, 1, 20, 0);
      expect(daysBetween(from, to), 0);
    });

    test('next day returns 1', () {
      final from = DateTime(2023, 10, 1);
      final to = DateTime(2023, 10, 2);
      expect(daysBetween(from, to), 1);
    });

    test('next day late from early to returns 1', () {
      final from = DateTime(2023, 10, 1, 23, 59);
      final to = DateTime(2023, 10, 2, 0, 1);
      expect(daysBetween(from, to), 1);
    });

    test('multi-day difference', () {
      final from = DateTime(2023, 10, 1);
      final to = DateTime(2023, 10, 10);
      expect(daysBetween(from, to), 9);
    });

    test('across months', () {
      final from = DateTime(2023, 9, 30);
      final to = DateTime(2023, 10, 1);
      expect(daysBetween(from, to), 1);
    });

    test('across years', () {
      final from = DateTime(2023, 12, 31);
      final to = DateTime(2024, 1, 1);
      expect(daysBetween(from, to), 1);
    });

    test('leap year Feb 28 to Mar 1', () {
      final from = DateTime(2024, 2, 28);
      final to = DateTime(2024, 3, 1);
      expect(daysBetween(from, to), 2);
    });

    test('non-leap year Feb 28 to Mar 1', () {
      final from = DateTime(2023, 2, 28);
      final to = DateTime(2023, 3, 1);
      expect(daysBetween(from, to), 1);
    });

    test('to before from returns negative', () {
      final from = DateTime(2023, 10, 2);
      final to = DateTime(2023, 10, 1);
      expect(daysBetween(from, to), -1);
    });

    test('large difference', () {
      final from = DateTime(2020, 1, 1);
      final to = DateTime(2023, 1, 1);
      // 2020 (leap), 2021, 2022
      // 366 + 365 + 365 = 1096
      expect(daysBetween(from, to), 1096);
    });

    test('DST transition spring (missing hour)', () {
      // 2023 spring DST was March 12.
      final from = DateTime(2023, 3, 12);
      final to = DateTime(2023, 3, 13);
      expect(daysBetween(from, to), 1);
    });

    test('DST transition fall (extra hour)', () {
      // 2023 fall DST was Nov 5.
      final from = DateTime(2023, 11, 5);
      final to = DateTime(2023, 11, 6);
      expect(daysBetween(from, to), 1);
    });
  });

  group('absoluteZero', () {
    test('converts -0.0 to 0.0', () {
      final result = absoluteZero(-0.0);
      expect(result, 0.0);
      expect(result.isNegative, isFalse);
    });

    test('keeps 0.0 as 0.0', () {
      final result = absoluteZero(0.0);
      expect(result, 0.0);
      expect(result.isNegative, isFalse);
    });

    test('keeps positive numbers unchanged', () {
      expect(absoluteZero(5.5), 5.5);
      expect(absoluteZero(100.0), 100.0);
    });

    test('keeps negative numbers (other than -0.0) unchanged', () {
      expect(absoluteZero(-5.5), -5.5);
      expect(absoluteZero(-100.0), -100.0);
    });

    test('handles infinity', () {
      expect(absoluteZero(double.infinity), double.infinity);
      expect(absoluteZero(double.negativeInfinity), double.negativeInfinity);
    });

    test('handles NaN', () {
      expect(absoluteZero(double.nan).isNaN, isTrue);
    });
  });

  group('absoluteZeroNull', () {
    test('returns null for null', () {
      expect(absoluteZeroNull(null), isNull);
    });

    test('converts -0.0 to 0.0', () {
      final result = absoluteZeroNull(-0.0);
      expect(result, 0.0);
      expect(result?.isNegative, isFalse);
    });

    test('keeps 0.0 as 0.0', () {
      final result = absoluteZeroNull(0.0);
      expect(result, 0.0);
      expect(result?.isNegative, isFalse);
    });

    test('keeps positive numbers unchanged', () {
      expect(absoluteZeroNull(5.5), 5.5);
      expect(absoluteZeroNull(100.0), 100.0);
    });

    test('keeps negative numbers (other than -0.0) unchanged', () {
      expect(absoluteZeroNull(-5.5), -5.5);
      expect(absoluteZeroNull(-100.0), -100.0);
    });

    test('handles infinity', () {
      expect(absoluteZeroNull(double.infinity), double.infinity);
      expect(
        absoluteZeroNull(double.negativeInfinity),
        double.negativeInfinity,
      );
    });

    test('handles NaN', () {
      expect(absoluteZeroNull(double.nan)?.isNaN, isTrue);
    });
  });

  group('removeLastCharacter', () {
    test('returns empty string when given an empty string', () {
      expect(removeLastCharacter(''), '');
    });

    test('returns empty string when given a single-character string', () {
      expect(removeLastCharacter('a'), '');
    });

    test('removes the last character of a multi-character string', () {
      expect(removeLastCharacter('hello'), 'hell');
      expect(removeLastCharacter('123.45'), '123.4');
    });

    test('exhibits broken surrogate pair behavior with emojis', () {
      // The current implementation uses text.substring(0, text.length - 1)
      // which truncates string by UTF-16 code units. Emojis are typically
      // 2 code units, so removing the last code unit leaves an invalid character.
      final emoji = '😊';
      expect(emoji.length, 2);
      final result = removeLastCharacter(emoji);
      expect(result.length, 1);
      // It leaves half of the surrogate pair (the high surrogate)
      expect(result, emoji.substring(0, 1));

      final textWithEmoji = 'Hello😊';
      expect(textWithEmoji.length, 7);
      expect(removeLastCharacter(textWithEmoji),
          'Hello\ud83d'); // 😊 is \ud83d\ude0a
    });
  });
  group('countDecimalDigits', () {
    test('returns 0 for strings without a decimal point', () {
      expect(countDecimalDigits('100'), 0);
      expect(countDecimalDigits('hello'), 0);
      expect(countDecimalDigits(''), 0);
    });

    test('returns correct count for standard decimals', () {
      expect(countDecimalDigits('10.5'), 1);
      expect(countDecimalDigits('3.14159'), 5);
      expect(countDecimalDigits('0.001'), 3);
    });

    test('handles decimal point at the beginning', () {
      expect(countDecimalDigits('.75'), 2);
    });

    test('handles decimal point at the end', () {
      expect(countDecimalDigits('42.'), 0);
    });

    test('handles strings with multiple decimal points', () {
      // The current implementation uses indexOf('.'), so it will count
      // all characters after the *first* decimal point.
      expect(countDecimalDigits('1.2.3'), 3); // "2.3" -> length 3
    });
  });

  group('convertToPercent', () {
    setUp(() {
      appStateSettings.clear();
      appStateSettings["percentagePrecision"] = 0;
      appStateSettings["obscureAmounts"] = false;
      appStateSettings["obscureAmountsMagnitude"] = false;
    });

    test('basic percentage conversion without decimals', () {
      expect(convertToPercent(50.123), "50%");
    });

    test('basic percentage conversion with decimals', () {
      expect(convertToPercent(50.123, numberDecimals: 2), "50.12%");
    });

    test('obscuring amounts basic', () {
      appStateSettings["obscureAmounts"] = true;
      expect(convertToPercent(50.123), "•••%");
    });

    test('obscuring amounts with magnitude', () {
      appStateSettings["obscureAmounts"] = true;
      appStateSettings["obscureAmountsMagnitude"] = true;
      expect(convertToPercent(50.123), "••%");
      expect(convertToPercent(100.123), "•••%");
      expect(convertToPercent(0), "•%");
    });

    test('forceReveal overrides obscuring', () {
      appStateSettings["obscureAmounts"] = true;
      expect(convertToPercent(50.123, forceReveal: true), "50%");
    });

    test('useLessThanZero for close to zero values', () {
      expect(convertToPercent(0.4, useLessThanZero: true), "< 1%");
    });

    test('shouldRemoveTrailingZeroes removes trailing zeroes', () {
      expect(
        convertToPercent(
          50.100,
          numberDecimals: 3,
          shouldRemoveTrailingZeroes: true,
        ),
        "50.1%",
      );
      expect(
        convertToPercent(
          50.000,
          numberDecimals: 3,
          shouldRemoveTrailingZeroes: true,
        ),
        "50%",
      );
    });

    test('handles edge cases', () {
      expect(convertToPercent(double.nan), "0%");
      expect(convertToPercent(0.0), "0%");
      expect(convertToPercent(10.0, finalNumber: 0.0), "0%");
    });

    test('uses appStateSettings for default precision', () {
      appStateSettings["percentagePrecision"] = 3;
      expect(convertToPercent(50.1234), "50.123%");
    });
  });

  group('hasDecimalPoints', () {
    test('returns false for null', () {
      expect(hasDecimalPoints(null), isFalse);
    });

    test('returns false for integers represented as doubles', () {
      expect(hasDecimalPoints(1.0), isFalse);
      expect(hasDecimalPoints(0.0), isFalse);
      expect(hasDecimalPoints(-5.0), isFalse);
      expect(hasDecimalPoints(100.0), isFalse);
    });

    test('returns true for numbers with decimal values', () {
      expect(hasDecimalPoints(1.5), isTrue);
      expect(hasDecimalPoints(0.01), isTrue);
      expect(hasDecimalPoints(-5.99), isTrue);
      expect(hasDecimalPoints(3.14159), isTrue);
    });

    test(
      'handles small values close to zero (without scientific notation)',
      () {
        expect(hasDecimalPoints(0.0001), isTrue);
        expect(hasDecimalPoints(-0.0001), isTrue);
      },
    );
  });

  group('cleanupNoteStringWithURLs', () {
    test('removes standard http URL', () {
      final input = "Check out this link: http://example.com/page";
      final expected = "Check out this link: example.com";
      expect(cleanupNoteStringWithURLs(input), expected);
    });

    test('removes standard https URL', () {
      final input = "Here is a secure link https://www.google.com/?q=flutter";
      final expected = "Here is a secure link google.com";
      expect(cleanupNoteStringWithURLs(input), expected);
    });

    test('removes multiple URLs', () {
      final input =
          "Read this https://example.com/ first, then go to http://test.org/page";
      final expected = "Read this example.com first, then go to test.org";
      expect(cleanupNoteStringWithURLs(input), expected);
    });

    test('does nothing to string without URLs', () {
      final input = "This is a normal note without any links.";
      expect(cleanupNoteStringWithURLs(input), input);
    });

    test('handles empty string', () {
      final input = "";
      expect(cleanupNoteStringWithURLs(input), "");
    });

    test('handles string containing only a URL', () {
      final input = "https://example.com";
      expect(cleanupNoteStringWithURLs(input), "example.com");
    });

    test('handles URL with trailing slash', () {
      final input = "Link: https://example.com/ ";
      final expected = "Link: example.com";
      expect(cleanupNoteStringWithURLs(input), expected);
    });

    test('handles URL with query parameters', () {
      final input = "Search here: https://example.com/search?q=dart&lang=en";
      final expected = "Search here: example.com";
      expect(cleanupNoteStringWithURLs(input), expected);
    });
  });

  group('absoluteZeroString', () {
    test('converts "-0" to "0"', () {
      expect(absoluteZeroString("-0"), "0");
    });

    test('removes the minus sign from a zero with decimals', () {
      expect(absoluteZeroString("-0.0"), "0.0");
      expect(absoluteZeroString("-0.00"), "0.00");
    });

    test('keeps the minus sign on small non-zero numbers', () {
      expect(absoluteZeroString("-0.01"), "-0.01");
      expect(absoluteZeroString("-0.10"), "-0.10");
    });

    test('returns "0" unmodified', () {
      expect(absoluteZeroString("0"), "0");
    });

    test('returns standard positive numbers unmodified', () {
      expect(absoluteZeroString("5"), "5");
      expect(absoluteZeroString("100"), "100");
    });

    test('returns standard negative numbers unmodified', () {
      expect(absoluteZeroString("-5"), "-5");
      expect(absoluteZeroString("-100"), "-100");
    });

    test('returns empty string unmodified', () {
      expect(absoluteZeroString(""), "");
    });

    test('returns non-numeric strings unmodified', () {
      expect(absoluteZeroString("hello"), "hello");
      expect(absoluteZeroString("abc-0"), "abc-0");
    });
  });

  group('getDomainNameFromURL', () {
    test('extracts domain from standard https URL', () {
      expect(getDomainNameFromURL('https://example.com'), 'example.com');
    });

    test('extracts domain from standard http URL', () {
      expect(getDomainNameFromURL('http://example.com'), 'example.com');
    });

    test('ignores www subdomain', () {
      expect(getDomainNameFromURL('www.example.com'), 'example.com');
      expect(getDomainNameFromURL('https://www.example.com'), 'example.com');
    });

    test('extracts domain from URL with path', () {
      expect(
          getDomainNameFromURL('example.com/path/to/resource'), 'example.com');
      expect(
          getDomainNameFromURL('https://www.example.com/path'), 'example.com');
    });

    test('extracts domain from URL with query parameters', () {
      expect(getDomainNameFromURL('example.com?query=1&b=2'), 'example.com');
      expect(getDomainNameFromURL('https://example.com/path?query=1'),
          'example.com');
    });

    test('extracts domain from URL with fragment', () {
      // The current regex implementation does not trim hash fragments
      expect(
          getDomainNameFromURL('example.com#section'), 'example.com#section');
      expect(getDomainNameFromURL('https://example.com/path#section'),
          'example.com');
    });

    test('ignores basic authentication', () {
      expect(getDomainNameFromURL('user:pass@example.com'), 'example.com');
      expect(
          getDomainNameFromURL('https://user:pass@example.com'), 'example.com');
    });

    test('ignores ports', () {
      expect(getDomainNameFromURL('example.com:8080'), 'example.com');
      expect(
          getDomainNameFromURL('https://example.com:8080/path'), 'example.com');
    });

    test('keeps other subdomains', () {
      expect(getDomainNameFromURL('subdomain.example.com'),
          'subdomain.example.com');
      expect(getDomainNameFromURL('https://sub.subdomain.example.com'),
          'sub.subdomain.example.com');
    });

    test('handles invalid or empty strings gracefully', () {
      expect(getDomainNameFromURL('not a url'), 'not a url');
      expect(getDomainNameFromURL(''), '');
    });
  });
}
