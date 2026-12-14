import '../services/economy_config.dart';

/// The games that take turns being "today's game". Only games that can be lost
/// (a wrong answer, a crash, a failed round) belong here, because hearts are lives:
/// losing costs a heart and with none left you are done for the day.
/// New games join when they have a clear way to lose.
enum DailyGame {
  trivia,
  wordSprint,
  spellCheck,
  unscramble,
  quickMath,
  numberSeries,
  walkInTheirShoes,
  blockStack,
  laneRacer,
}

/// Same date, same game, on every device, with nothing stored.
/// The games are dealt in rounds: every game plays once before any plays again,
/// the order changes each round, and a game never plays two days running.
DailyGame dailyGameFor(DateTime date) {
  final games = DailyGame.values;
  final n = games.length;
  final day = _epochDay(date);
  final round = _floorDiv(day, n);
  final slot = day - round * n;

  final order = _dealt(round, games);
  // A new round must not open with the game that closed the last round.
  if (slot == 0 || slot == 1) {
    final previousLast = _dealt(round - 1, games).last;
    if (order.first == previousLast) {
      final t = order[0];
      order[0] = order[1];
      order[1] = t;
    }
  }
  return order[slot];
}

/// Days since a fixed date, counted by calendar date so the time of day and clock changes do not matter.
int _epochDay(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2024, 1, 1)).inDays;

int _floorDiv(int a, int b) => (a / b).floor();

/// The games in this round's order: a shuffle seeded by the round number.
List<DailyGame> _dealt(int round, List<DailyGame> games) {
  final out = List<DailyGame>.of(games);
  var s = (round * 0x9E3779B1 + 0x85EBCA6B) & 0xFFFFFFFF;
  int next() {
    // mulberry32: small, fast, the same everywhere.
    s = (s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = s;
    t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF;
    t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return (t ^ (t >> 14)) & 0xFFFFFFFF;
  }

  for (var i = out.length - 1; i > 0; i--) {
    final j = next() % (i + 1);
    final tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

/// What a revive costs and how many are allowed in a day. Pure.
class ReviveRules {
  const ReviveRules._();

  static int get perDay => EconomyConfig.revivesPerDay;

  /// Cost of the next revive after [usedToday] (30, then 60). Null when none are left today.
  static int? costFor(int usedToday) {
    if (usedToday < 0) return EconomyConfig.reviveBaseCost;
    if (usedToday >= perDay) return null;
    var c = EconomyConfig.reviveBaseCost;
    for (var i = 0; i < usedToday; i++) {
      c = (c * EconomyConfig.reviveMultiplier).clamp(EconomyConfig.reviveBaseCost, EconomyConfig.reviveCostCap);
    }
    return c;
  }
}

/// What a game offers after you lose a round.
enum AfterLoss {
  /// Hearts left: play again.
  playAgain,

  /// No hearts, but a paid revive is still allowed today.
  revive,

  /// No hearts and no revives left: done until tomorrow.
  doneForToday,
}

AfterLoss afterLoss({required int heartsLeft, required int revivesUsedToday}) {
  if (heartsLeft > 0) return AfterLoss.playAgain;
  return ReviveRules.costFor(revivesUsedToday) != null ? AfterLoss.revive : AfterLoss.doneForToday;
}
