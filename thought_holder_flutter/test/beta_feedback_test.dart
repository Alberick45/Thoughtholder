import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/config/update_config.dart';
import 'package:thought_holder_flutter/services/app_update_service.dart';
import 'package:thought_holder_flutter/services/beta_feedback.dart';

BetaFeedback _fb({String message = 'The Capture button is hard to find'}) => BetaFeedback(
      mood: BetaMood.confusing,
      area: BetaArea.capture,
      message: message,
      appVersion: '1.7.4',
      build: 130,
      platform: 'android',
      createdAt: DateTime.utc(2026, 12, 5, 10),
    );

void main() {
  group('BetaFeedback', () {
    test('one tap on a mood is enough to send; words are optional', () {
      expect(BetaFeedback.canSend(mood: null), isFalse);
      expect(BetaFeedback.canSend(mood: BetaMood.broken), isTrue);
    });

    test('plain text has the feeling, the place, the words and the app version', () {
      final t = _fb().toPlainText();
      expect(t, contains('I got confused'));
      expect(t, contains('Where: Capture'));
      expect(t, contains('The Capture button is hard to find'));
      expect(t, contains('ThoughtHolder 1.7.4 (build 130) on android'));
    });

    test('an empty message still says something useful', () {
      expect(_fb(message: '  ').toPlainText(), contains('just the feeling'));
    });

    test('long messages are capped so the mail link stays short', () {
      final long = _fb(message: 'x' * 5000);
      expect(long.cleanMessage.length, BetaFeedbackConfig.maxMessageLength);
    });

    test('no mail link until an address is configured, then spaces are %20 not +', () {
      expect(_fb().toMailto(address: ''), isNull);
      final m = _fb().toMailto(address: 'team@example.com')!;
      expect(m.scheme, 'mailto');
      expect(m.path, 'team@example.com');
      expect(m.toString(), isNot(contains('+')));
      expect(m.toString(), contains('%5BThoughtHolder%20beta%5D'));
    });

    test('json round trip keeps everything', () {
      final back = BetaFeedback.fromJson(_fb().toJson());
      expect(back.mood, BetaMood.confusing);
      expect(back.area, BetaArea.capture);
      expect(back.build, 130);
      expect(back.createdAt, DateTime.utc(2026, 12, 5, 10));
    });
  });

  group('BetaFeedbackStore', () {
    test('damaged or empty data reads as an empty list and never throws', () {
      expect(BetaFeedbackStore.decode(''), isEmpty);
      expect(BetaFeedbackStore.decode('{not json'), isEmpty);
      expect(BetaFeedbackStore.decode('{"a":1}'), isEmpty);
    });

    test('newest first, capped at maxSaved', () {
      var list = <BetaFeedback>[];
      for (var i = 0; i < BetaFeedbackConfig.maxSaved + 5; i++) {
        list = BetaFeedbackStore.add(list, _fb(message: 'note $i'));
      }
      expect(list.length, BetaFeedbackConfig.maxSaved);
      expect(list.first.message, 'note ${BetaFeedbackConfig.maxSaved + 4}');
      expect(BetaFeedbackStore.decode(BetaFeedbackStore.encode(list)).length, list.length);
    });
  });

  group('Release channels', () {
    test('beta tags are recognised and reduced to a plain number for the phone', () {
      expect(ReleaseChannel.isBetaVersion('1.7.4-beta.2'), isTrue);
      expect(ReleaseChannel.isBetaVersion('1.7.4'), isFalse);
      expect(ReleaseChannel.baseVersion('1.7.4-beta.2'), '1.7.4');
      expect(ReleaseChannel.baseVersion('v1.7.4'), '1.7.4');
    });

    test('a beta never counts as newer than the public release of the same version', () {
      // Same number, so the build number decides: the public build is made after the beta.
      expect(AppUpdateService.compareSemVer('1.7.4-beta.1', '1.7.4'), 0);
    });

    test('beta manifest lives on its own release, not on "latest"', () {
      expect(UpdateConfig.betaManifestUrl, contains('/releases/download/${UpdateConfig.betaChannelTag}/'));
      expect(UpdateConfig.betaManifestUrl, isNot(contains('/latest/')));
      expect(UpdateConfig.stableManifestUrl, contains('/releases/latest/download/version.json'));
    });
  });
}
