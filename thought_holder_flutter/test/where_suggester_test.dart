import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/where_suggester.dart';

void main() {
  test('suggests laptop for keyboard/computer words', () {
    expect(WhereSuggester.suggest('Reply to email on laptop'), 'laptop');
    expect(WhereSuggester.suggest('Write the report in VS Code'), 'laptop');
  });

  test('suggests out for errands/shops', () {
    expect(WhereSuggester.suggest('Buy groceries at the market'), 'out');
    expect(WhereSuggester.suggest('Pick up package from post office'), 'out');
  });

  test('suggests anywhere for calls/reading/thinking', () {
    expect(WhereSuggester.suggest('Call mom'), 'anywhere');
    expect(WhereSuggester.suggest('Read chapter 3'), 'anywhere');
  });

  test('returns unset when unclear', () {
    expect(WhereSuggester.suggest('Plan Q3'), 'unset');
    expect(WhereSuggester.suggest('Fix the thing'), 'unset');
  });
}
