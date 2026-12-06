/// The "add a thought a day" prize. Pure rules, no storage, so they are easy to test.
///
/// The idea: a person with nothing to sort has two honest ways to earn hearts and
/// coins in the games: finish tasks that are already sorted (Task Sprint), or write
/// down a real thought. Thoughts cannot be rushed, because the prize is once a day
/// and only a real sentence counts. It can be coaxed, because a daily streak grows
/// a bigger prize.
class ThoughtBonusRules {
  static const int dailyCoins = 5;
  static const int streakPrizeEvery = 7; // every 7th day in a row
  static const int streakPrizeCoins = 20;
  static const int streakPrizeHearts = 1;
  static const int minWords = 3;
  static const int minLetters = 8;
}

/// What one day's prize is, and the streak it leaves behind.
class ThoughtBonus {
  final int coins;
  final int halfHearts; // two halves make a heart
  final int fullHearts;
  final int streak;
  const ThoughtBonus({required this.coins, required this.halfHearts, required this.fullHearts, required this.streak});

  /// The prize in halves, for storing.
  int get totalHalves => halfHearts + fullHearts * 2;

  bool get isStreakPrize => fullHearts > 0;
}

/// Does this text look like a real thought rather than a tap or a placeholder?
bool countsAsRealThought(String content) {
  final text = content.trim();
  if (text == 'Quick Note') return false;
  final words = text.split(RegExp(r'\s+')).where((w) => RegExp(r'[A-Za-z0-9À-￿]').hasMatch(w)).length;
  final letters = RegExp(r'[A-Za-z0-9À-￿]').allMatches(text).length;
  return words >= ThoughtBonusRules.minWords && letters >= ThoughtBonusRules.minLetters;
}

/// Date strings are `yyyy-MM-dd`, the same form the rest of the app stores.
String bonusDayString(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The prize for adding a thought today, or null when today's prize is already taken.
/// [lastDay] is the last day a prize was taken ('' for never); [streak] the run up to then.
ThoughtBonus? planThoughtBonus({required String lastDay, required int streak, required DateTime now}) {
  final today = bonusDayString(now);
  if (lastDay == today) return null;
  final yesterday = bonusDayString(DateTime(now.year, now.month, now.day).subtract(const Duration(hours: 12)));
  final next = lastDay == yesterday ? streak + 1 : 1;
  final big = next % ThoughtBonusRules.streakPrizeEvery == 0;
  return ThoughtBonus(
    coins: ThoughtBonusRules.dailyCoins + (big ? ThoughtBonusRules.streakPrizeCoins : 0),
    halfHearts: 1,
    fullHearts: big ? ThoughtBonusRules.streakPrizeHearts : 0,
    streak: next,
  );
}

/// Adds [halves] to a heart count that may already hold a loose half.
/// Returns whole hearts to add and whether a half is left over.
({int hearts, bool half}) combineHalves({required bool hadHalf, required int halves}) {
  final total = (hadHalf ? 1 : 0) + halves;
  return (hearts: total ~/ 2, half: total.isOdd);
}

/// One friendly line for the saved-thought message.
String thoughtBonusMessage(ThoughtBonus b, {required bool nowWhole}) {
  final prize = StringBuffer('+${b.coins} coins');
  if (b.fullHearts > 0) {
    prize.write(', +${b.fullHearts} heart and half a heart');
  } else {
    prize.write(nowWhole ? ', and a heart is whole' : ', and half a heart');
  }
  final tail = b.streak > 1 ? ' Day ${b.streak} in a row.' : ' Come back tomorrow for more.';
  return 'Thought of the day: $prize.$tail';
}
