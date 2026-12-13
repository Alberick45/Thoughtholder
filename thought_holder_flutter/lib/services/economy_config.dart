class EconomyConfig {
  static const int dailyGoalCoinReward = 25;
  static const int levelUpCoinReward = 20;
  static const int mainGoalBonusXp = 10;

  // Sort game / review
  static const int sortBatchSize = 5;
  static const int sortBatchReward = 10;
  static const int reviewBatchSize = 3;
  static const int reviewBatchReward = 10;
  static const int dailySortCoinCap = 100;
  static const int reviewItemCooldownDays = 14;

  // Trivia
  // Hearts are shared by every game. They refill daily and are earned by sorting.
  static const int livesPerDay = 5;
  static const int heartsCap = 10;
  static const int heartCostToPlay = 1; // entering a mind game
  static const int sortedPerHeart = 5; // sort this many ideas, earn 1 heart
  static const int sprintHalvesPerDay = 4; // Task Sprint pays up to 2 hearts a day (in halves)
  static const int heartCoinCost = 20; // coins (from any game) to play without a heart
  static const int reviveBaseCost = 30;
  static const int reviveMultiplier = 2;
  static const int reviveCostCap = 480;
  static const int revivesPerDay = 2; // paid revives allowed in one day (hearts are lives)
  static const int triviaQuestionsPerLevel = 5;
  static const int triviaLevelCoinReward = 5;
  static const int triviaLevelXpReward = 10;
  static const int hint5050Cost = 10;
  static const int hintSkipCost = 15;
  static const int hintRevealCost = 20;

  // v1.6.0 difficulty rewards: index 0 unused
  static const List<int> triviaXpByDifficulty = [0, 1, 2, 3, 5, 8];
  static const List<int> triviaCoinsByDifficulty = [0, 0, 0, 1, 2, 4];
  static const int triviaLevelCompletionBonusCoins = 5;
  static const int triviaPerfectLevelBonusCoins = 10;
  static const int triviaDailyCoinCap = 40;
  static const int triviaDailyXpCap = 50; // main XP cap; trivia rank uncapped
  static const int triviaLevelsPerTier = 10;
  static const int dailyQuestsBonusCoins = 10;
  static const int triviaQuestionsPerRankLevel = 5;
  static const int gameDailyXpCap = 150; // XP the brain games can add per day
}
