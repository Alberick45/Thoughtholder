import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'nudge_messages.dart';

/// Keeps the home-screen widget's line of text up to date.
class WidgetSync {
  static String? _last;

  static Future<void> update(NudgeContext ctx,
      {required bool showWords, List<String> dayLines = const [], List<String> nightLines = const [], List<String> buttonLines = const []}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final line = widgetHeadline(ctx, showWords: showWords);
    final hearts = ctx.hearts;
    final key = '$line|$hearts|${ctx.allowGames}|${dayLines.join('\n')}';
    if (key == _last) return;
    _last = key;
    try {
      await HomeWidget.saveWidgetData<String>('headline', line);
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
