import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Guards the guards: if someone weakens the release or CI safety rails, a
/// test fails and says why. Reads the repo files from the repo root.
String _read(String rel) => File('../$rel').readAsStringSync();

void main() {
  group('release pipeline safety', () {
    final release = _read('.github/workflows/release.yml');

    test('a verify job exists and every build waits for it', () {
      expect(release, contains('verify:'));
      expect(RegExp(r'build-android:[\s\S]*?needs: verify').hasMatch(release), isTrue);
      expect(RegExp(r'build-windows:[\s\S]*?needs: verify').hasMatch(release), isTrue);
      expect(release, contains('needs: [verify, build-android, build-windows]'));
    });

    test('verify checks the tag shape, the pubspec version, main, and runs tests', () {
      expect(release, contains('does not match pubspec.yaml'));
      expect(release, contains('is not on main'));
      expect(release, contains('flutter test'));
    });

    test('beta tags publish as pre-releases and update the beta channel', () {
      expect(release, contains('prerelease: true'));
      expect(release, contains('beta-channel'));
      expect(release, contains('-beta'));
    });
  });

  group('repo protection files', () {
    test('CI runs analyze and tests on every pull request and push to main', () {
      final ci = _read('.github/workflows/ci.yml');
      expect(ci, contains('pull_request'));
      expect(ci, contains('flutter analyze'));
      expect(ci, contains('flutter test'));
    });

    test('hooks, code owners and the protection guide exist', () {
      for (final f in [
        'tool/hooks/pre-commit',
        'tool/hooks/pre-push',
        '.github/CODEOWNERS',
        '.github/pull_request_template.md',
        'thought_holder_flutter/docs/PROTECTING_THE_REPO.md',
      ]) {
        expect(File('../$f').existsSync(), isTrue, reason: '$f must exist');
      }
    });

    test('keys and secrets stay out of git', () {
      final ignore = _read('.gitignore');
      for (final p in ['*.jks', '*.keystore', 'key.properties', '.env']) {
        expect(ignore, contains(p));
      }
    });
  });
}
