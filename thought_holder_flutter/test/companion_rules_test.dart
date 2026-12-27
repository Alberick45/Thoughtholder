import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/companion_rules.dart';

void main() {
  test('briefing shows once per day after hour when enabled', () {
    final now = DateTime(2026, 1, 2, 9, 5);
    expect(CompanionRules.shouldShowBriefing(enabled: true, now: now, lastDate: '', ignoredCount: 0, ignoredDate: ''), true);
    expect(CompanionRules.shouldShowBriefing(enabled: true, now: now, lastDate: '2026-01-02', ignoredCount: 0, ignoredDate: ''), false);
  });

  test('briefing/checkin stop after two ignored', () {
    final now = DateTime(2026, 1, 2, 13, 0);
    expect(CompanionRules.shouldShowBriefing(enabled: true, now: now, lastDate: '', ignoredCount: 2, ignoredDate: '2026-01-02'), false);
    expect(CompanionRules.shouldShowCheckin(enabled: true, now: now, lastDate: '', briefingDate: '2026-01-02', ignoredCount: 2, ignoredDate: '2026-01-02'), false);
  });

  test('checkin requires briefing same day and hour', () {
    final now = DateTime(2026, 1, 2, 13, 0);
    expect(CompanionRules.shouldShowCheckin(enabled: true, now: now, lastDate: '', briefingDate: '2026-01-02', ignoredCount: 0, ignoredDate: ''), true);
    expect(CompanionRules.shouldShowCheckin(enabled: true, now: now, lastDate: '', briefingDate: '', ignoredCount: 0, ignoredDate: ''), false);
  });
}
