class TriviaQuestion {
  final String id;
  final int level;
  final String category;
  final String difficulty;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String? explanation;
  final String source;
  final String sourceUrl;
  final String license;
  final String licenseUrl;

  const TriviaQuestion({
    required this.id,
    required this.level,
    required this.category,
    required this.difficulty,
    required this.question,
    required this.options,
    required this.correctIndex,
    this.explanation,
    this.source = 'Unknown',
    this.sourceUrl = '',
    this.license = 'Unknown',
    this.licenseUrl = '',
  });

  factory TriviaQuestion.fromJson(Map<String, dynamic> j) => TriviaQuestion(
        id: j['id'].toString(),
        level: (j['level'] as num? ?? 1).toInt(),
        category: (j['category'] ?? 'General Knowledge').toString(),
        difficulty: (j['difficulty'] ?? 'medium').toString(),
        question: j['question'].toString(),
        options: (j['options'] as List).map((e) => e.toString()).toList(),
        correctIndex: (j['correctIndex'] as num).toInt(),
        explanation: j['explanation']?.toString(),
        source: (j['source'] ?? 'Unknown').toString(),
        sourceUrl: (j['sourceUrl'] ?? '').toString(),
        license: (j['license'] ?? 'Unknown').toString(),
        licenseUrl: (j['licenseUrl'] ?? '').toString(),
      );
}

class TriviaPack {
  final String id;
  final String name;
  final int unlockCost;
  final List<TriviaQuestion> questions;
  const TriviaPack({required this.id, required this.name, required this.unlockCost, required this.questions});
}
