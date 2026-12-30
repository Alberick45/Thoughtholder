import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/widget_tasks.dart';
import 'package:thought_holder_flutter/widgets/more_text.dart';
import 'package:thought_holder_flutter/utils/my_words.dart';
import 'package:thought_holder_flutter/utils/words.dart';

void main() {
  test('the widget gets whole words and leaves out what was ticked', () {
    final json = widgetTasksJson([
      {'id': 'a', 'content': 'Walk ten minutes before breakfast', 'bucket': 'Health'},
      {'id': 'b', 'content': 'Call home', 'bucket': null},
    ], [
      {'name': 'Health', 'kind': 'project'},
    ], ticked: {'b'});
    expect(json, '[{"id":"a","text":"Walk ten minutes before breakfast","goal":"Health"}]');
    expect(tickedIds('["a",5]'), ['a']);
    expect(tickedIds('not json'), isEmpty);
  });

  testWidgets('long text opens a bit at a time', (tester) async {
    final long = List.filled(120, 'word').join(' ');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 300, child: SingleChildScrollView(child: MoreText(long, style: const TextStyle(fontSize: 14)))),
      ),
    ));
    double height() => tester.getSize(find.text(long)).height;
    final first = height();
    await tester.tap(find.text('More'));
    await tester.pump();
    final second = height();
    expect(second, greaterThan(first));
    await tester.tap(find.text('Less'));
    await tester.pump();
    expect(height(), first);
  });

  test('lines use goals and own notes, and change over the day', () {
    final lines = dayLines(goals: ['Start a business'], own: ['I finish what I start']);
    expect(lines, contains('You want "Start a business". See what is next.'));
    expect(lines, contains('I finish what I start'));
    expect(lines.any((l) => l.contains('{goal}')), isFalse);
    final nine = DateTime(2027, 1, 4, 9);
    expect(lineFor(nine), isNot(lineFor(nine.add(wordsChangeEvery))));
    expect(lineFor(nine), isNot(lineFor(nine, skip: 1)));
  });

  test('cheeky lines can be turned off, and nights stay calm', () {
    final gentle = dayLines(cheeky: false);
    expect(gentle.any((l) => funnyWords.contains(l) || pushWords.contains(l)), isFalse);
    expect(nightWords, contains(lineFor(DateTime(2027, 1, 4, 23))));
  });

  test('the widget button starts with an action and stays short', () {
    final lines = buttonLines();
    expect(lines.first, 'Start here');
    expect(lines, contains('Small steps still count.'));
    expect(lines.every((l) => l.length <= 30), isTrue);
  });

  test('only short notes tagged Revisit are used', () {
    expect(
      ownWords([
        {'content': 'breathe', 'tags': '#revisit'},
        {'content': 'x' * 200, 'tags': '#revisit'},
        {'content': 'shopping', 'tags': '#work'},
      ]),
      ['breathe'],
    );
  });
}
