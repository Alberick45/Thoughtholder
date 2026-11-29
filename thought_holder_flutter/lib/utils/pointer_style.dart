import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mouse pointer choices for computers. Windows only lets an app pick from the
/// system's own pointer shapes, so these are the shapes on offer.
class PointerStyle {
  static const idleChoices = ['arrow', 'cross', 'text'];
  static const hoverChoices = ['hand', 'arrow', 'cross', 'grab'];
  static const glowChoices = ['off', 'soft', 'strong'];

  static const labels = {
    'arrow': 'Arrow',
    'cross': 'Crosshair',
    'text': 'Text cursor',
    'hand': 'Pointing hand',
    'grab': 'Open hand',
    'off': 'Off',
    'soft': 'Soft',
    'strong': 'Strong',
  };

  static MouseCursor cursorFor(String name) {
    switch (name) {
      case 'cross':
        return SystemMouseCursors.precise;
      case 'text':
        return SystemMouseCursors.text;
      case 'hand':
        return SystemMouseCursors.click;
      case 'grab':
        return SystemMouseCursors.grab;
      default:
        return SystemMouseCursors.basic;
    }
  }

  /// How strongly things light up under the pointer.
  static double glowAlpha(String level) {
    switch (level) {
      case 'off':
        return 0;
      case 'strong':
        return 0.30;
      default:
        return 0.14;
    }
  }

  /// What the pointer looks like over a button or card. Set once by the app
  /// from settings so every card and button can read it without a provider.
  static MouseCursor hover = SystemMouseCursors.click;
}
