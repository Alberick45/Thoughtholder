import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/natural_date_parser.dart';

void main() {
  group('NaturalDateParser', () {
    final now = DateTime(2026, 6, 10, 12, 0); // Wed

    test('parses today/tomorrow/next week', () {
      expect(NaturalDateParser.parse('today', now: now), DateTime(2026, 6, 10, 9, 0));
      expect(NaturalDateParser.parse('tomorrow', now: now), DateTime(2026, 6, 11, 9, 0));
      expect(NaturalDateParser.parse('next week', now: now), DateTime(2026, 6, 17, 9, 0));
    });

    test('parses weekday and next weekday', () {
      expect(NaturalDateParser.parse('friday', now: now), DateTime(2026, 6, 12, 9, 0));
      expect(NaturalDateParser.parse('next monday', now: now), DateTime(2026, 6, 15, 9, 0));
      expect(NaturalDateParser.parse('next friday', now: now), DateTime(2026, 6, 19, 9, 0));
    });

    test('parses in N days/weeks', () {
      expect(NaturalDateParser.parse('in 3 days', now: now), DateTime(2026, 6, 13, 9, 0));
      expect(NaturalDateParser.parse('in 2 weeks', now: now), DateTime(2026, 6, 24, 9, 0));
    });

    test('returns null for unknown text', () {
      expect(NaturalDateParser.parse('someday', now: now), isNull);
      expect(NaturalDateParser.parse('', now: now), isNull);
    });
  });
}
