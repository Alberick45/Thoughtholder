import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/widgets/plan_day_sheet.dart';

Map<String, dynamic> t(String id, {Map<String, dynamic>? extra}) => {'id': id, ...?extra};

void main() {
  final main = [
    t('a'),
    t('b'),
    t('c', extra: {'done': 1}),
    t('d', extra: {'recurrence': 'daily'}),
    t('e'),
    t('f', extra: {'status': 'completed'}),
  ];

  test('extras are open, not planned, not waiting already, and not repeating', () {
    final out = extrasOnMain(main, {'a'}, (id) => id == 'e');
    expect(out.map((x) => x['id']), ['b']);
  });

  test('a repeating task is never moved out of the way', () {
    expect(extrasOnMain(main, {}, (_) => false).any((x) => x['id'] == 'd'), isFalse);
  });

  test('nothing extra when everything on Main is planned', () {
    expect(extrasOnMain([t('a'), t('b')], {'a', 'b'}, (_) => false), isEmpty);
  });
}
