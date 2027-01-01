import '../utils/goals.dart';
import 'package:flutter/foundation.dart';
import 'package:local_notifier/local_notifier.dart';

import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/companion_rules.dart';
import '../utils/do_next_picker.dart';
import '../utils/title_generator.dart';

class WindowsCompanionService {
  WindowsCompanionService._();
  static final WindowsCompanionService instance = WindowsCompanionService._();

  bool _inited = false;

  Future<void> init() async {
    if (_inited || kIsWeb) return;
    if (!(defaultTargetPlatform == TargetPlatform.windows)) return;
    try {
      await localNotifier.setup(appName: 'ThoughtHolder');
      _inited = true;
    } catch (e) {
      debugPrint('[Companion] init skipped: $e');
    }
  }

  String _todayKey(DateTime now) =>
      '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  Map<String, dynamic>? _pickNext(ThoughtProvider provider, SettingsService? settings) {
    final goals = goalsInOrder(provider.buckets, settings?.goalChoice);
    final pool = goals.isEmpty ? provider.thoughts : helpful(provider.thoughts, goals, settings!.goalUnder);
    final candidates = pool.where((t) {
      final b = t['bucket'];
      final filed = b != null && b.toString().trim().isNotEmpty;
      final trashed = (t['trashed'] as int? ?? 0) == 1;
      final done = (t['done'] as int? ?? 0) == 1 || (t['status'] as String?) == 'completed';
      return filed && !trashed && !done;
    }).map((e) => Map<String, dynamic>.from(e)).toList();
    final picked = DoNextPicker.apply(candidates);
    return picked.isEmpty ? null : picked.first;
  }

  Future<void> maybeShowDailyNudges(SettingsService settings, ThoughtProvider provider, {DateTime? now}) async {
    if (!_inited) await init();
    if (!_inited) return;
    final t = now ?? DateTime.now();
    final today = _todayKey(t);
    final ignoredCount = settings.ignoredBriefingDate == today ? settings.ignoredBriefingCount : 0;
    final next = _pickNext(provider, settings);

    if (CompanionRules.shouldShowBriefing(
      enabled: settings.dailyBriefingEnabled,
      now: t,
      lastDate: settings.lastDailyBriefingDate,
      ignoredCount: ignoredCount,
      ignoredDate: settings.ignoredBriefingDate,
    )) {
      await _notify(
        title: 'One small thing for today',
        body: next == null ? 'Open ThoughtHolder and pick one tiny next step.' : TitleGenerator.getIdeaName(next),
      );
      await settings.setLastDailyBriefingDate(today);
      return; // max 1 at a time
    }

    if (CompanionRules.shouldShowCheckin(
      enabled: settings.middayCheckinEnabled,
      now: t,
      lastDate: settings.lastMiddayCheckinDate,
      briefingDate: settings.lastDailyBriefingDate,
      ignoredCount: ignoredCount,
      ignoredDate: settings.ignoredBriefingDate,
    )) {
      await _notify(
        title: 'Still on track?',
        body: next == null ? 'If you have 5 minutes, pick one small thing.' : 'Next up: ${TitleGenerator.getIdeaName(next)}',
      );
      await settings.setLastMiddayCheckinDate(today);
    }
  }

  Future<void> showLostNudge(ThoughtProvider provider, [SettingsService? settings]) async {
    if (!_inited) await init();
    if (!_inited) return;
    final next = _pickNext(provider, settings);
    await _notify(
      title: 'Next small step',
      body: next == null ? 'Capture one thought, then pick a 2-minute start.' : TitleGenerator.getIdeaName(next),
    );
  }

  Future<void> _notify({required String title, required String body}) async {
    try {
      final n = LocalNotification(title: title, body: body);
      await n.show();
    } catch (e) {
      debugPrint('[Companion] notify failed: $e');
    }
  }
}
