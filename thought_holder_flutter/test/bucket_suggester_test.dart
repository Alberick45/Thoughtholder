import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/bucket_suggester.dart';

void main() {
  group('tokens', () {
    test('drops filler words and short words, normalises plurals', () {
      expect(BucketSuggester.tokens('I need to buy the eggs and milk'), containsAll(['buy', 'egg', 'milk']));
      expect(BucketSuggester.tokens('I need to buy the eggs and milk'), isNot(contains('the')));
      expect(BucketSuggester.tokens('a an of to'), isEmpty);
    });
  });

  group('suggest', () {
    const buckets = ['Groceries', 'Work', 'Acme Client', 'Health'];
    final samples = {
      'Groceries': ['buy milk and eggs', 'rice and tomatoes', 'bread from the market'],
      'Work': ['weekly report', 'team meeting agenda', 'email the manager', 'budget review', 'plan sprint'],
      'Acme Client': ['acme invoice follow up', 'acme logo feedback'],
      'Health': ['book dentist', 'morning run'],
    };

    test('matches by bucket name', () {
      final s = BucketSuggester.suggest(text: 'pick up groceries tonight', buckets: buckets, samples: samples);
      expect(s.first.name, 'Groceries');
      expect(s.first.reason, contains('Matches'));
    });

    test('learns from what is already filed (no name match needed)', () {
      final s = BucketSuggester.suggest(text: 'buy eggs', buckets: buckets, samples: samples);
      expect(s.first.name, 'Groceries');
    });

    test('prefers the more specific bucket when both could fit', () {
      // "report" appears in Work; "acme" only in the small, specific bucket.
      final s = BucketSuggester.suggest(text: 'send acme the weekly report', buckets: buckets, samples: samples);
      expect(s.first.name, 'Acme Client');
      expect(s.map((x) => x.name), contains('Work')); // the broad one is still offered
    });

    test('returns at most max suggestions and never Raw', () {
      final s = BucketSuggester.suggest(
        text: 'team report budget acme eggs run',
        buckets: [...buckets, 'Raw'],
        samples: samples,
        max: 2,
      );
      expect(s.length, lessThanOrEqualTo(2));
      expect(s.any((x) => x.name.toLowerCase() == 'raw'), isFalse);
    });

    test('offers the classifier idea as a NEW bucket when nothing existing fits', () {
      final s = BucketSuggester.suggest(
        text: 'tune the guitar before practice',
        buckets: buckets,
        samples: samples,
        classifierGuess: 'Hobby',
      );
      final hobby = s.firstWhere((x) => x.name == 'Hobby');
      expect(hobby.isNew, isTrue);
    });

    test('does not suggest a new bucket that already exists', () {
      final s = BucketSuggester.suggest(
        text: 'doctor visit',
        buckets: buckets,
        samples: samples,
        classifierGuess: 'Health',
      );
      expect(s.where((x) => x.isNew), isEmpty);
      expect(s.first.name, 'Health');
    });

    test('falls back to recently used buckets so there is always something to tap', () {
      final s = BucketSuggester.suggest(
        text: 'xyzzy plugh',
        buckets: buckets,
        samples: samples,
        recent: ['Work', 'Health'],
      );
      expect(s.map((x) => x.name), ['Work', 'Health']);
      expect(s.every((x) => x.reason == 'Used recently'), isTrue);
    });

    test('works with no history at all', () {
      final s = BucketSuggester.suggest(text: 'something', buckets: const [], classifierGuess: 'Projects');
      expect(s.single.isNew, isTrue);
    });
  });
}
