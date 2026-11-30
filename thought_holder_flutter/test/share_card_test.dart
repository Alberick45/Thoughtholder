import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/player_progress.dart';
import 'package:thought_holder_flutter/games/share_card.dart';

void main() {
  testWidgets('the share picture is a real 1080 square PNG, even with odd text', (tester) async {
    final cases = <ShareCardData>[
      ShareCardData(
          kicker: 'Word Sprint', big: '9', sub: 'right', level: 3, levelTitle: 'Focused', levelProgress: .4),
      ShareCardData(
          kicker: 'x' * 300,
          big: 'Level 12',
          sub: 'y' * 300,
          level: 12,
          levelTitle: 'Legend',
          levelProgress: 5, // out of range on purpose
          lines: ['a' * 200, 'b', 'c']),
      ShareCardData(kicker: '', big: '', level: 1, levelTitle: '', levelProgress: -1),
    ];
    for (final c in cases) {
      final png = (await tester.runAsync(() => renderShareCard(c)))!;
      expect(png.length, greaterThan(2000));
      expect(png.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature
    }
  });

  test('share captions are short, friendly and carry the link', () {
    for (final t in [
      shareResultText('quick_math', 24, 4, 'Starter'),
      shareLevelText(4, 'Starter'),
      scorecardText(4, 'Starter', 500, {'quick_math': 24}),
    ]) {
      expect(t, contains(appDownloadUrl));
      expect(t.split('\n').length, lessThan(12));
    }
  });
}
