import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/onboarding_screen.dart';
import 'package:thought_holder_flutter/services/app_identity.dart';

void main() {
  test('the app says what it is for, in the same words everywhere', () {
    expect(AppIdentity.tagline.toLowerCase(), contains('set down'));
    expect(AppIdentity.promise, startsWith(AppIdentity.tagline));
    expect(AppIdentity.loop, ['Capture', 'Sort', 'Make it doable', 'Focus', 'Done']);
    expect(AppIdentity.trayTooltip('Ctrl+Shift+B'), contains('Ctrl+Shift+B'));
    expect(AppIdentity.trayTooltip('Ctrl+Shift+B'), contains(AppIdentity.name));
  });

  test('the first tour page explains the purpose before any feature', () {
    final first = kTourPages.first;
    expect(first.title.toLowerCase(), contains('holds your thoughts'));
    for (final step in AppIdentity.loop) {
      expect(first.body, contains(step));
    }
  });
}
