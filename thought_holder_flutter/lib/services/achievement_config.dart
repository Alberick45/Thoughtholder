class AchievementDef {
  final String id;
  final String name;
  final String description;
  final String tier; // easy, medium, hard, extreme
  final int target;
  final int coinReward;
  final bool hidden;
  const AchievementDef({required this.id, required this.name, required this.description, required this.tier, required this.target, required this.coinReward, this.hidden = false});
}

class AchievementConfig {
  static const List<AchievementDef> all = [
    AchievementDef(id: 'first_sort', name: 'First Sort', description: 'Sort 1 thought.', tier: 'easy', target: 1, coinReward: 5),
    AchievementDef(id: 'sort_10', name: 'Tidy Mind', description: 'Sort 10 thoughts.', tier: 'easy', target: 10, coinReward: 10),
    AchievementDef(id: 'trivia_level_2', name: 'Level Up', description: 'Complete your first trivia level.', tier: 'easy', target: 2, coinReward: 5),
    AchievementDef(id: 'main_first', name: 'On Main', description: 'Complete your Main goal once.', tier: 'easy', target: 1, coinReward: 10),
    AchievementDef(id: 'streak_3', name: 'Warming Up', description: 'Reach a 3-day streak.', tier: 'easy', target: 3, coinReward: 10),
    AchievementDef(id: 'trivia_level_10', name: 'Trivia Climber', description: 'Reach trivia level 10.', tier: 'medium', target: 10, coinReward: 40),
    AchievementDef(id: 'trivia_500_correct', name: 'Know-It-All', description: 'Answer 500 trivia questions correctly.', tier: 'hard', target: 500, coinReward: 120),
    AchievementDef(id: 'sort_50', name: 'Sorter', description: 'Sort 50 thoughts.', tier: 'medium', target: 50, coinReward: 20),
    AchievementDef(id: 'sort_1000', name: 'Sorting Legend', description: 'Sort 1000 thoughts.', tier: 'extreme', target: 1000, coinReward: 150, hidden: true),
    AchievementDef(id: 'trivia_first_correct', name: 'First Correct', description: 'Answer 1 trivia question correctly.', tier: 'easy', target: 1, coinReward: 5),
    AchievementDef(id: 'trivia_100_correct', name: 'Trivia Century', description: 'Answer 100 trivia questions correctly.', tier: 'hard', target: 100, coinReward: 60),
    AchievementDef(id: 'trivia_50_streak', name: 'Unstoppable', description: 'Get 100 correct answers in a row.', tier: 'extreme', target: 100, coinReward: 200, hidden: true),
    AchievementDef(id: 'trivia_10_perfect', name: 'Perfect Run', description: 'Complete 10 perfect trivia levels in a row.', tier: 'extreme', target: 10, coinReward: 150, hidden: true),
    AchievementDef(id: 'trivia_level_50', name: 'Trivia Master', description: 'Reach trivia level 50.', tier: 'extreme', target: 50, coinReward: 200, hidden: true),
    AchievementDef(id: 'streak_7', name: 'Week Streak', description: 'Reach a 7-day streak.', tier: 'medium', target: 7, coinReward: 25),
    AchievementDef(id: 'streak_30', name: '30-Day Streak', description: 'Reach a 30-day streak.', tier: 'extreme', target: 30, coinReward: 150, hidden: true),
    AchievementDef(id: 'main_30_days', name: 'Mainstay', description: 'Complete Main goal on 30 days.', tier: 'extreme', target: 30, coinReward: 150, hidden: true),
    AchievementDef(id: 'expert_50_correct', name: 'Expert Mind', description: 'Answer 50 Expert (difficulty 5) questions correctly.', tier: 'extreme', target: 50, coinReward: 120, hidden: true),
  ];
  static AchievementDef? byId(String id) {
    for (final a in all) { if (a.id == id) return a; }
    return null;
  }
}
