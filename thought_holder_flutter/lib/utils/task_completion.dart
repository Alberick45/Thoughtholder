import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/achievement_service.dart';
import '../services/gamification_service.dart';
import '../services/reward_feedback_service.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../widgets/motion.dart';
import 'global_error_handler.dart';
import 'title_generator.dart';

/// The goal a step was just finished in, so Today can ask what comes next.
final ValueNotifier<String?> justFinishedIn = ValueNotifier(null);

/// Marks a task done and plays the normal reward flow (XP, level up, daily goal).
/// Shared by Today and Focus so both reward exactly the same way.
/// Returns the XP earned.
Future<int> completeMainTask(
  BuildContext context,
  ThoughtProvider provider,
  Map<String, dynamic> task, {
  bool showUndo = true,
}) async {
  final settings = context.read<SettingsService>();
  final messenger = ScaffoldMessenger.of(context);
  final rootCtx = GlobalErrorHandler.navigatorKey.currentContext ?? context;
  final name = TitleGenerator.getIdeaName(task);
  final id = task['id'];
  final overlay = GlobalErrorHandler.navigatorKey.currentState?.overlay ?? Overlay.maybeOf(context);
  showDoneBurst(overlay, still: reduceMotion(context, settings));
  unawaited(settings.unsnoozeTask(id));
  final xp = await provider.markDone(id, true);
  justFinishedIn.value = task['bucket']?.toString();
  final reward = GamificationService.instance.consumePendingRewardEvent();
  if (rootCtx.mounted) {
    RewardFeedbackService.showTaskReward(rootCtx, xp: xp, settings: settings);
    if (reward != null) {
      await RewardFeedbackService.maybeShowLevelUp(rootCtx, event: reward, settings: settings);
    }
    await RewardFeedbackService.maybeShowDailyGoal(rootCtx, game: GamificationService.instance, settings: settings);
  }
  unawaited(AchievementService.instance.refresh()); // bookkeeping must never block the next task
  if (showUndo) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('Done: $name'),
      action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            justFinishedIn.value = null;
            provider.markDone(id, false);
          }),
    ));
  }
  return xp;
}
