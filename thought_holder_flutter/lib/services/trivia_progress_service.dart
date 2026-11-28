import 'package:sqflite/sqflite.dart';
import '../database_helper.dart';
import 'economy_config.dart';

class TriviaProgressService {
  TriviaProgressService._();
  static final TriviaProgressService instance = TriviaProgressService._();

  Future<Database> get _db async => DatabaseHelper.instance.database;

  Future<int> _getInt(String key, int def) async {
    final db = await _db;
    final rows = await db.query('trivia_rank', where: 'key=?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return def;
    return int.tryParse(rows.first['value']?.toString() ?? '') ?? def;
  }

  Future<void> _setInt(String key, int value) async {
    final db = await _db;
    await db.insert('trivia_rank', {'key': key, 'value': '$value'}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getRankLevel() => _getInt('rank_level', 1);
  Future<int> getLevelProgress() => _getInt('level_progress', 0); // 0-4 within level
  Future<int> getBestAnswerStreak() => _getInt('best_answer_streak', 0);
  Future<int> getCurrentAnswerStreak() => _getInt('current_answer_streak', 0);
  Future<int> getTotalAnswered() => _getInt('total_answered', 0);
  Future<int> getTotalCorrect() => _getInt('total_correct', 0);
  Future<int> getPerfectLevelsInRow() => _getInt('perfect_levels_in_row', 0);

  Future<Map<String, dynamic>> getState() async {
    return {
      'rankLevel': await getRankLevel(),
      'levelProgress': await getLevelProgress(),
      'bestStreak': await getBestAnswerStreak(),
      'currentStreak': await getCurrentAnswerStreak(),
      'totalAnswered': await getTotalAnswered(),
      'totalCorrect': await getTotalCorrect(),
      'perfectLevelsInRow': await getPerfectLevelsInRow(),
    };
  }

  String tierTitleForLevel(int level) {
    final tier = ((level - 1) ~/ EconomyConfig.triviaLevelsPerTier) + 1;
    const titles = ['Novice', 'Apprentice', 'Scholar', 'Expert', 'Sage', 'Master', 'Grandmaster', 'Legend', 'Mythic', 'Immortal'];
    return titles[(tier - 1).clamp(0, titles.length - 1)];
  }

  Future<void> recordQuestionResult({required bool correct}) async {
    final total = await getTotalAnswered();
    final correctTotal = await getTotalCorrect();
    var streak = await getCurrentAnswerStreak();
    var best = await getBestAnswerStreak();
    streak = correct ? streak + 1 : 0;
    if (streak > best) best = streak;
    await _setInt('total_answered', total + 1);
    await _setInt('total_correct', correctTotal + (correct ? 1 : 0));
    await _setInt('current_answer_streak', streak);
    await _setInt('best_answer_streak', best);
  }

  Future<Map<String, dynamic>> completeRankLevel({required bool perfect}) async {
    var level = await getRankLevel();
    var progress = await getLevelProgress();
    var perfectRow = await getPerfectLevelsInRow();
    level += 1;
    progress = 0;
    perfectRow = perfect ? perfectRow + 1 : 0;
    await _setInt('rank_level', level);
    await _setInt('level_progress', progress);
    await _setInt('perfect_levels_in_row', perfectRow);
    return {'newLevel': level, 'perfectRow': perfectRow, 'tierUp': (level - 1) % EconomyConfig.triviaLevelsPerTier == 0};
  }

  Future<void> setLevelProgress(int p) => _setInt('level_progress', p.clamp(0, EconomyConfig.triviaQuestionsPerRankLevel - 1));
}
