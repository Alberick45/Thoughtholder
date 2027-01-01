import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/board_fill.dart';
import '../utils/next_action.dart';
import '../utils/today_list.dart';

bool _filling = false;

/// Keeps goal steps and put-off tasks on the Board.
Future<void> fillBoard(ThoughtProvider provider, SettingsService settings) async {
  if (_filling) return; // pinning reloads the ideas, which calls this again
  _filling = true;
  try {
    final marks = settings.todayMarks;
    final now = DateTime.now();
    final add = boardAdditions(
      // Chosen goals have their own rows on Today, so they are not doubled here.
      goalSteps: settings.goalChoice == null ? projectNextSteps(provider.thoughts, provider.buckets) : const [],
      putOff: provider.thoughts.where((t) => settings.isSnoozed(t['id']) && !provider.isDone(t)),
      todayIds: {
        for (final t in tasksInState(provider.thoughts, marks, TodayState.today, now))
          if (!settings.isSnoozed(t['id'])) '${t['id']}',
      },
      pinnedIds: {for (final t in provider.pinnedThoughts) '${t['id']}'},
      offered: settings.boardOffered,
      room: ThoughtProvider.maxBoardPins - provider.pinnedCount,
    );
    final added = <String>[];
    for (final id in add) {
      if (await provider.pinToBoard(id)) added.add(id);
    }
    if (added.isNotEmpty) await settings.noteBoardOffered(added);
  } finally {
    _filling = false;
  }
}
