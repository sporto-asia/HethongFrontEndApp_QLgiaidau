import 'package:flutter_test/flutter_test.dart';
import 'package:app_quanly_giaidau/core/utils/json_parser.dart';

void main() {
  group('JsonParser.parseString', () {
    test('returns strings unchanged', () {
      expect(JsonParser.parseString('abc'), 'abc');
      expect(JsonParser.parseString(''), '');
    });

    test('converts numbers and bools to text', () {
      expect(JsonParser.parseString(42), '42');
      expect(JsonParser.parseString(15.0), '15');
      expect(JsonParser.parseString(1.5), '1.5');
      expect(JsonParser.parseString(true), 'true');
    });

    test('returns null for null, maps, lists and non-finite numbers', () {
      expect(JsonParser.parseString(null), isNull);
      expect(JsonParser.parseString(<String, dynamic>{'a': 1}), isNull);
      expect(JsonParser.parseString(<dynamic>[1]), isNull);
      expect(JsonParser.parseString(double.nan), isNull);
    });
  });

  group('JsonParser.parseInt', () {
    test('returns ints unchanged', () {
      expect(JsonParser.parseInt(3), 3);
      expect(JsonParser.parseInt(-2), -2);
    });

    test('reads doubles and numeric strings', () {
      expect(JsonParser.parseInt(3.0), 3);
      expect(JsonParser.parseInt(3.9), 3);
      expect(JsonParser.parseInt('7'), 7);
      expect(JsonParser.parseInt(' 8 '), 8);
      expect(JsonParser.parseInt('2.0'), 2);
    });

    test('returns null for unreadable values without throwing', () {
      expect(JsonParser.parseInt(null), isNull);
      expect(JsonParser.parseInt('abc'), isNull);
      expect(JsonParser.parseInt(''), isNull);
      expect(JsonParser.parseInt(true), isNull);
      expect(JsonParser.parseInt(<dynamic>[]), isNull);
      expect(JsonParser.parseInt(double.nan), isNull);
      expect(JsonParser.parseInt(double.infinity), isNull);
    });
  });

  group('JsonParser.parseDouble', () {
    test('reads numbers and numeric strings', () {
      expect(JsonParser.parseDouble(1.5), 1.5);
      expect(JsonParser.parseDouble(2), 2.0);
      expect(JsonParser.parseDouble('2.5'), 2.5);
    });

    test('returns null for unreadable values', () {
      expect(JsonParser.parseDouble(null), isNull);
      expect(JsonParser.parseDouble('x'), isNull);
      expect(JsonParser.parseDouble(<String, dynamic>{}), isNull);
      expect(JsonParser.parseDouble(double.nan), isNull);
    });
  });

  group('JsonParser.parseBool', () {
    test('returns bools unchanged', () {
      expect(JsonParser.parseBool(true), isTrue);
      expect(JsonParser.parseBool(false), isFalse);
    });

    test('reads text and 1/0', () {
      expect(JsonParser.parseBool('true'), isTrue);
      expect(JsonParser.parseBool('FALSE'), isFalse);
      expect(JsonParser.parseBool(1), isTrue);
      expect(JsonParser.parseBool(0), isFalse);
      expect(JsonParser.parseBool('1'), isTrue);
    });

    test('returns null for unreadable values', () {
      expect(JsonParser.parseBool(null), isNull);
      expect(JsonParser.parseBool('yes'), isNull);
      expect(JsonParser.parseBool(2), isNull);
      expect(JsonParser.parseBool(<dynamic>[]), isNull);
    });
  });

  group('JsonParser.parseMap', () {
    test('returns string-keyed maps unchanged', () {
      final value = <String, dynamic>{'id': 1};
      expect(JsonParser.parseMap(value), same(value));
    });

    test('converts other maps to string keys', () {
      expect(JsonParser.parseMap(<dynamic, dynamic>{1: 'a'}), {'1': 'a'});
    });

    test('returns null for non-map values', () {
      expect(JsonParser.parseMap(null), isNull);
      expect(JsonParser.parseMap('user-1'), isNull);
      expect(JsonParser.parseMap(<dynamic>[]), isNull);
    });
  });

  group('JsonParser.parseDateTime', () {
    test('parses ISO strings without converting to local time', () {
      final result = JsonParser.parseDateTime('2026-12-10T07:00:00Z');
      expect(result, isNotNull);
      expect(result!.isUtc, isTrue);
      expect(result, DateTime.utc(2026, 12, 10, 7));
    });

    test('returns DateTime values unchanged', () {
      final value = DateTime(2026, 1, 2);
      expect(JsonParser.parseDateTime(value), same(value));
    });

    test('returns null for unreadable values', () {
      expect(JsonParser.parseDateTime(null), isNull);
      expect(JsonParser.parseDateTime('not-a-date'), isNull);
      expect(JsonParser.parseDateTime(12345), isNull);
    });
  });
}
