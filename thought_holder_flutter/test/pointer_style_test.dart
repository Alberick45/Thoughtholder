import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/pointer_style.dart';

void main() {
  test('every offered pointer maps to a real system pointer', () {
    expect(PointerStyle.cursorFor('arrow'), SystemMouseCursors.basic);
    expect(PointerStyle.cursorFor('cross'), SystemMouseCursors.precise);
    expect(PointerStyle.cursorFor('hand'), SystemMouseCursors.click);
    expect(PointerStyle.cursorFor('grab'), SystemMouseCursors.grab);
    expect(PointerStyle.cursorFor('unknown'), SystemMouseCursors.basic);
    for (final o in [...PointerStyle.idleChoices, ...PointerStyle.hoverChoices, ...PointerStyle.glowChoices]) {
      expect(PointerStyle.labels.containsKey(o), isTrue, reason: o);
    }
  });

  test('highlight strength grows from off to strong', () {
    expect(PointerStyle.glowAlpha('off'), 0);
    expect(PointerStyle.glowAlpha('soft') < PointerStyle.glowAlpha('strong'), isTrue);
  });
}
