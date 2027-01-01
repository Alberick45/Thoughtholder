import 'utils/goals.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:local_notifier/local_notifier.dart';
import 'desktop_manager.dart';
import 'navigation_service.dart';
import 'services/nudge_messages.dart';
import 'services/nudge_planner.dart';
import 'services/widget_sync.dart';
import 'services/widget_tasks.dart';
import 'utils/sub_steps.dart';
import 'settings_service.dart';
import 'thought_provider.dart';
import 'utils/my_words.dart';
import 'utils/next_action.dart';
import 'utils/today_list.dart';
import 'utils/words.dart';

class NotificationService extends ChangeNotifier {
  static const MethodChannel _channel =
      MethodChannel('com.thoughtholder.app/notifications');

  Timer? _schedulerTimer;
  NavigationNotifier? _navigation;
  ThoughtProvider? _provider;
  SettingsService? _settings;
  Timer? _replanTimer;
  Timer? _snoozeTimer;
  NudgeMessage? _lastShown;
  int _slot = 0;

  NotificationService() {
    if (!kIsWeb && Platform.isAndroid) {
      _channel.setMethodCallHandler(_handleNativeCall);
    } else if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      _initDesktopNotifications();
    }
    // Check every minute if a scheduled notification is due
    _schedulerTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkScheduledNudges();
    });
  }

  Future<void> _initDesktopNotifications() async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await localNotifier.setup(
        appName: 'ThoughtHolder',
        shortcutPolicy: ShortcutPolicy.requireCreate,
      );
    } catch (e) {
      debugPrint('[NotificationService] localNotifier.setup error: $e');
    }
  }

  void updateDependencies({
    required NavigationNotifier navigation,
    required ThoughtProvider provider,
    required SettingsService settings,
  }) {
    _provider?.removeListener(replanSoon);
    _settings?.removeListener(replanSoon);
    _navigation = navigation;
    _provider = provider;
    _settings = settings;
    provider.addListener(replanSoon);
    settings.addListener(replanSoon);

    // Sync quick capture notification state
    syncQuickCaptureNotification();
    replanSoon();
  }

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  /// What the nudge should talk about right now.
  NudgeContext buildContext({int seed = 0}) {
    final settings = _settings;
    final provider = _provider;
    if (settings == null || provider == null) return NudgeContext(seed: seed);
    Map<String, dynamic>? task;
    final pinned = settings.startHereTaskId;
    if (pinned != null) {
      for (final t in provider.sortedThoughts) {
        if (t['id'] == pinned && !settings.isSnoozed(pinned)) task = t;
      }
    }
    // Same order as Today: today's tasks first, then a project's next step.
    final marks = settings.todayMarks;
    final now = DateTime.now();
    final today = tasksInState(provider.thoughts, marks, TodayState.today, now);
    final asking = tasksInState(provider.thoughts, marks, TodayState.ask, now);
    for (final t in today) {
      if (task != null) break;
      if (!settings.isSnoozed('${t['id']}')) task = t;
    }
    final goals = goalsInOrder(provider.buckets, settings.goalChoice);
    final steps0 = goals.isEmpty
        ? projectNextSteps(provider.thoughts, goalBuckets(provider.buckets, settings.goalChoice), isSnoozed: settings.isSnoozed)
        : goalNextSteps(goals, provider.thoughts, settings.goalUnder, settings.isSnoozed);
    if (steps0.isNotEmpty) task ??= steps0.first;
    String? stepText;
    var stepNo = 0, stepCount = 0;
    if (task != null) {
      final steps = parseSubSteps(task['sub_steps']);
      final idx = currentStepIndex(task['next_sub_step_index'], steps.length);
      if (steps.isNotEmpty && idx < steps.length) {
        stepText = steps[idx];
        stepNo = idx + 1;
        stepCount = steps.length;
      }
    }
    return NudgeContext(
      mainTitle: task == null ? null : (task['content'] as String?),
      mainReason: task == null ? null : RankingEngine.getReason(task),
      leftover: asking.isEmpty ? null : asking.first['content'] as String?,
      unplanned: today.isEmpty && provider.thoughts.isNotEmpty,
      stepText: stepText,
      stepNumber: stepNo,
      stepCount: stepCount,
      unsorted: provider.unsortedThoughts.length,
      hearts: settings.hearts,
      allowGames: settings.labsEnabled && settings.nudgeGames,
      seed: seed,
    );
  }

  /// Today's tasks for the widget; with none, the best next idea.
  List<Map<String, dynamic>> _widgetSuggestions(ThoughtProvider provider, SettingsService settings) {
    final goals = goalsInOrder(provider.buckets, settings.goalChoice);
    final today = suggestions(
        tasksInState(provider.thoughts, settings.todayMarks, TodayState.today, DateTime.now()),
        provider.thoughts, goalBuckets(provider.buckets, settings.goalChoice),
        isSnoozed: settings.isSnoozed,
        pinned: settings.startHereTaskId,
        goalSteps: goals.isEmpty ? null : goalNextSteps(goals, provider.thoughts, settings.goalUnder, settings.isSnoozed));
    if (today.isNotEmpty) return today;
    // The fallback must help a goal too.
    final best = goals.isEmpty
        ? provider.bestNextThought
        : helpful(provider.sortedThoughts, goals, settings.goalUnder)
            .where((t) => !settings.isSnoozed('${t['id']}'))
            .firstOrNull;
    if (best == null || settings.isSnoozed('${best['id']}') || !isSuggestable(best, provider.buckets)) return const [];
    return [best];
  }

  /// Re-plans the upcoming nudges shortly after something changed.
  void replanSoon() {
    _replanTimer?.cancel();
    _replanTimer = Timer(const Duration(seconds: 3), replanNow);
  }

  /// On Android the phone itself delivers reminders, so they arrive even when
  /// the app is closed. Here we hand it the next two days of finished messages.
  Future<void> replanNow() async {
    final settings = _settings;
    if (settings == null || !_isAndroid) return;
    if (_provider != null) await WidgetSync.applyTicks(_provider!);
    final base = buildContext();
    final showWords = settings.showWordsOnLockScreen;
    final provider = _provider;
    unawaited(WidgetSync.update(
      base,
      showWords: showWords,
      // The person's own words go on the widget only if they allow that.
      dayLines: dayLines(
        goals: showWords && provider != null ? goalNames(goalBuckets(provider.buckets, settings.goalChoice)) : const [],
        own: showWords && provider != null ? ownWords(provider.thoughts) : const [],
        cheeky: settings.cheekyLines,
      ),
      nightLines: nightWords,
      buttonLines: buttonLines(),
      tasks: settings.widgetShowsTasks && provider != null
          ? widgetTasksJson(_widgetSuggestions(provider, settings), provider.buckets)
          : '[]',
      hint: settings.widgetShowsTasks ? '' : 'To see your tasks here, turn on Show my tasks on the widget in Settings',
    ));
    final plan = planNudges(
      now: DateTime.now(),
      startFrequency: settings.startHereFrequency,
      startTimes: settings.startHereTimes,
      captureFrequency: settings.captureReminderFrequency,
      captureTimes: settings.captureReminderTimes,
      quietStart: settings.quietHoursStart,
      quietEnd: settings.quietHoursEnd,
      base: base,
    );
    try {
      await _channel.invokeMethod('scheduleNudges', {
        'items': plan.map((n) => n.toJson()).toList(),
        'showWords': settings.showWordsOnLockScreen,
        'lastActive': settings.lastAppActiveTime,
      });
    } catch (e) {
      debugPrint("[NotificationService] scheduleNudges failed: " + e.toString());
    }
  }

  /// Call when the app goes to the background so the plan matches what you last saw.
  void onAppBackgrounded() => unawaited(replanNow());

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onNotificationTapped') {
      final route = call.arguments as String? ?? '';
      handleRoute(route);
    }
  }

  void handleRoute(String route) {
    if (_navigation == null) return;

    if (route.startsWith('thoughtholder://capture')) {
      _navigation?.goToCapture();
    } else if (route.startsWith('thoughtholder://next')) {
      _navigation?.goToToday(); // the widget's "see what's next", whatever taps are set to do
    } else if (route.startsWith('thoughtholder://starthere')) {
      final tapTarget = _settings?.startHereTapTarget ?? 'idea';
      if (tapTarget == 'capture') {
        _navigation?.goToCapture();
      } else {
        _navigation?.goToToday(); // Today shows the one thing to start with
      }
    } else if (route.startsWith('thoughtholder://unsorted')) {
      _navigation?.goToStream(subTab: 'unsorted');
    } else if (route.startsWith('thoughtholder://games')) {
      if (_settings?.labsEnabled == true) {
        _navigation?.goToGames();
      } else {
        _navigation?.goToToday();
      }
    } else if (route.startsWith('thoughtholder://snooze_1h')) {
      final again = _lastShown;
      _snoozeTimer?.cancel();
      if (again != null) {
        _snoozeTimer = Timer(const Duration(hours: 1), () => _show(again, force: true));
      }
    } else if (route.startsWith('thoughtholder://not_now')) {
      // Dismissed; nothing to do.
    }
  }

  // --- Quick Capture Notification ---
  Future<void> syncQuickCaptureNotification() async {
    final settings = _settings;
    if (settings == null) return;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        await _channel.invokeMethod('setQuickCapture', {
          'enabled': settings.quickCaptureNotification,
        });
      } catch (_) {}
    }
  }

  // --- Quiet Hours & 2-Hour Inactivity Verification ---
  bool isQuietHours(SettingsService settings) {
    return isInsideQuietHours(
      DateTime.now(),
      settings.quietHoursStart,
      settings.quietHoursEnd,
    );
  }

  bool isInsideQuietHours(
    DateTime now,
    String quietHoursStart,
    String quietHoursEnd,
  ) {
    final currentMinutes = now.hour * 60 + now.minute;

    final startParts = quietHoursStart.split(':');
    final endParts = quietHoursEnd.split(':');

    final startMinutes = (int.tryParse(startParts[0]) ?? 21) * 60 +
        (int.tryParse(startParts.length > 1 ? startParts[1] : '0') ?? 0);
    final endMinutes = (int.tryParse(endParts[0]) ?? 8) * 60 +
        (int.tryParse(endParts.length > 1 ? endParts[1] : '0') ?? 0);

    if (startMinutes > endMinutes) {
      // Overnight (e.g. 21:00 to 08:00)
      return currentMinutes >= startMinutes || currentMinutes < endMinutes;
    } else {
      return currentMinutes >= startMinutes && currentMinutes < endMinutes;
    }
  }

  bool wasAppOpenedInLastTwoHours(SettingsService settings) {
    return wasActiveInLastTwoHours(settings.lastAppActiveTime);
  }

  bool wasActiveInLastTwoHours(int lastActiveTime, {DateTime? now}) {
    if (lastActiveTime <= 0) return false;
    final current = now ?? DateTime.now();
    final diff = current.millisecondsSinceEpoch - lastActiveTime;
    return diff < const Duration(hours: 2).inMilliseconds;
  }

  // --- Showing a nudge ---------------------------------------------------

  /// Shows one finished message on this device right now.
  Future<void> _show(NudgeMessage msg, {bool isTest = false, bool force = false}) async {
    final settings = _settings;
    if (settings == null) return;
    _lastShown = msg;

    if (_isAndroid) {
      try {
        await _channel.invokeMethod('showNudge', {
          'kind': msg.kind.name,
          'title': msg.title,
          'body': msg.body,
          'route': msg.route,
          'publicText': msg.publicText,
          'showWords': settings.showWordsOnLockScreen,
        });
        if (!isTest) await settings.incrementNudgesSentToday();
      } catch (_) {}
    }

    final isDesktop = !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    if (isDesktop) {
      try {
        final notification = LocalNotification(
          identifier: 'nudge_${DateTime.now().millisecondsSinceEpoch}',
          title: msg.title,
          body: msg.body,
          actions: [
            LocalNotificationAction(text: 'Snooze 1 hour'),
            LocalNotificationAction(text: 'Not now'),
          ],
        );
        notification.onClick = () {
          handleRoute(_routeFor(msg, settings));
          DesktopManager.instance.showAndFocus();
        };
        notification.onClickAction = (actionIndex) {
          handleRoute(actionIndex == 0 ? 'thoughtholder://snooze_1h' : 'thoughtholder://not_now');
        };
        await notification.show();
        if (!isTest &&
            settings.popupNext &&
            (msg.kind == NudgeKind.startHere || msg.kind == NudgeKind.step)) {
          await DesktopManager.instance.showMini();
        }
        if (!isTest) await settings.incrementNudgesSentToday();
      } catch (e) {
        debugPrint('[NotificationService] Desktop notification error: ' + e.toString());
      }
    }
  }

  /// "Start here" nudges honour the setting that sends you to Capture instead.
  String _routeFor(NudgeMessage msg, SettingsService settings) {
    if ((msg.kind == NudgeKind.startHere || msg.kind == NudgeKind.step) &&
        settings.startHereTapTarget == 'capture') {
      return nudgeCaptureRoute;
    }
    return msg.route;
  }

  bool _allowedNow(SettingsService settings) =>
      !isQuietHours(settings) &&
      !wasAppOpenedInLastTwoHours(settings) &&
      settings.nudgesSentTodayCount < 3;

  // --- Start Here Nudge Logic (decided at send time, desktop and test) ----
  Future<void> triggerStartHereNudge({bool isTest = false}) async {
    final settings = _settings;
    final provider = _provider;
    if (settings == null || provider == null) return;
    if (!isTest) {
      if (settings.startHereFrequency == 'off') return;
      if (!_allowedNow(settings)) return;
    }
    var ctx = buildContext(seed: nudgeSeed(DateTime.now(), _slot++));
    final hasContent = (ctx.mainTitle ?? '').isNotEmpty || (ctx.stepText ?? '').isNotEmpty || ctx.unsorted > 0;
    if (!hasContent) {
      if (!isTest) return; // nothing to say: send nothing
      ctx = NudgeContext(
        mainTitle: 'Reply to the landlord',
        mainReason: 'Quick to finish · due soon',
        hearts: ctx.hearts,
        allowGames: false,
        seed: 0,
      );
    }
    await _show(composeStartHere(ctx), isTest: isTest);
  }

  // --- Gentle Capture Reminder Logic ---
  Future<void> triggerCaptureReminder({bool isTest = false}) async {
    final settings = _settings;
    if (settings == null) return;
    if (!isTest) {
      if (settings.captureReminderFrequency == 'off') return;
      if (!_allowedNow(settings)) return;
    }
    await _show(composeCapture(buildContext(seed: nudgeSeed(DateTime.now(), _slot++))), isTest: isTest);
  }

  /// A sample of the brain-break nudge, for the test button.
  Future<void> triggerGameNudge() async {
    final ctx = buildContext(seed: 3); // seed 3 always lands on the game message
    await _show(composeGame(ctx), isTest: true);
  }

  // --- Scheduled Checker (desktop only; Android is scheduled natively) ---
  void _checkScheduledNudges() {
    final settings = _settings;
    if (settings == null || _isAndroid) return;

    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    int limit(String f) => f == 'once' ? 1 : f == 'twice' ? 2 : f == 'thrice' ? 3 : 0;

    if (settings.startHereTimes.take(limit(settings.startHereFrequency)).contains(timeStr)) {
      triggerStartHereNudge();
    }
    if (settings.captureReminderTimes.take(limit(settings.captureReminderFrequency)).contains(timeStr)) {
      triggerCaptureReminder();
    }
  }

  // --- Send Me a Test ---
  Future<String> sendTestNotifications() async {
    final settings = _settings;
    if (settings == null) return 'Settings unavailable';

    final hasAnyEnabled = settings.quickCaptureNotification ||
        settings.startHereFrequency != 'off' ||
        settings.captureReminderFrequency != 'off';

    final List<String> sentList = [];

    if (hasAnyEnabled) {
      if (settings.quickCaptureNotification) {
        await syncQuickCaptureNotification();
        sentList.add('Quick Capture');
      }
      if (settings.startHereFrequency != 'off') {
        await triggerStartHereNudge(isTest: true);
        sentList.add('Start here');
      }
      if (settings.captureReminderFrequency != 'off') {
        await triggerCaptureReminder(isTest: true);
        sentList.add('Capture reminder');
      }
      if (settings.labsEnabled && settings.nudgeGames) {
        await triggerGameNudge();
        sentList.add('Brain break');
      }
      return 'Sent samples: ${sentList.join(', ')}';
    } else {
      await triggerStartHereNudge(isTest: true);
      await triggerCaptureReminder(isTest: true);
      if (settings.labsEnabled && settings.nudgeGames) await triggerGameNudge();
      return 'Sent demo samples. Turn on options above to schedule them!';
    }
  }

  @override
  void dispose() {
    _schedulerTimer?.cancel();
    _replanTimer?.cancel();
    _snoozeTimer?.cancel();
    _provider?.removeListener(replanSoon);
    _settings?.removeListener(replanSoon);
    super.dispose();
  }
}
