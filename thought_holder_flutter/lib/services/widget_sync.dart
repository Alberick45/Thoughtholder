import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../thought_provider.dart';
import '../utils/task_completion.dart';
import 'nudge_messages.dart';
import 'widget_tasks.dart';

/// Keeps the home-screen widget's line of text up to date.
class WidgetSync {
  static String? _last;

  static bool _applying = false;

  /// Saves what was ticked on the widget while the app was closed.
  static Future<void> applyTicks(ThoughtProvider provider) async {
    if (kIsWeb || !Platform.isAndroid || _applying || provider.thoughts.isEmpty) return;
    _applying = true;
    try {
      final ids = tickedIds(await HomeWidget.getWidgetData<String>('pending_done'));
      if (ids.isEmpty) return;
      for (final id in ids) {
        final task = provider.thoughts.where((t) => t['id'] == id).firstOrNull;
        if (task == null || (task['done'] as num?)?.toInt() == 1 || task['status'] == 'completed') continue;
        justFinishedIn.value = task['bucket']?.toString();
        await provider.markDone(id, true);
      }
      // Keep anything ticked while this was running.
      final left = tickedIds(await HomeWidget.getWidgetData<String>('pending_done')).where((id) => !ids.contains(id));
      await HomeWidget.saveWidgetData<String>('pending_done', jsonEncode(left.toList()));
      _last = null;
    } catch (e) {
      debugPrint('[WidgetSync] ${e.toString()}');
    } finally {
      _applying = false;
    }
  }

  static Future<void> update(NudgeContext ctx,
      {required bool showWords, List<String> dayLines = const [], List<String> nightLines = const [], List<String> buttonLines = const [], String tasks = '[]', String hint = ''}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final line = widgetHeadline(ctx, showWords: showWords);
    final hearts = ctx.hearts;
    final key = '$line|$hearts|${ctx.allowGames}|${dayLines.join('\n')}|$tasks|$hint';
    if (key == _last) return;
    _last = key;
    try {
      await HomeWidget.saveWidgetData<String>('headline', line);
      await HomeWidget.saveWidgetData<String>('tasks', tasks);
      await HomeWidget.saveWidgetData<String>('hint', hint);
      // The widget picks from these by the clock, so it changes while the app is closed.
      await HomeWidget.saveWidgetData<String>('cheer_day', dayLines.join('\n'));
      await HomeWidget.saveWidgetData<String>('cheer_night', nightLines.join('\n'));
      await HomeWidget.saveWidgetData<String>('buttons', buttonLines.join('\n'));
      await HomeWidget.saveWidgetData<String>(
          'game_line', ctx.allowGames ? (hearts > 0 ? 'Play · $hearts ♥' : 'Earn a ♥') : '');
      await HomeWidget.updateWidget(androidName: 'ThoughtWidgetProvider');
    } catch (e) {
      debugPrint('[WidgetSync] ${e.toString()}');
    }
  }
}
