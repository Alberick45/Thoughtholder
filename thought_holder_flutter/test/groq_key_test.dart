import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/connect_groq_modal.dart';

void main() {
  const key = 'gsk_abcdefghijklmnopqrstuvwxyz0123456789ABCD';

  test('finds a Groq key even with spaces, quotes or words around it', () {
    expect(extractGroqKey(key), key);
    expect(extractGroqKey('  "$key"  \n'), key);
    expect(extractGroqKey('Your key is $key, keep it safe'), key);
  });

  test('ignores things that are not a key', () {
    expect(extractGroqKey(null), isNull);
    expect(extractGroqKey(''), isNull);
    expect(extractGroqKey('hello world'), isNull);
    expect(extractGroqKey('gsk_short'), isNull);
  });
}
