import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../settings_service.dart';
import '../sound_service.dart';

/// Short names for the sounds the mind games use.
enum MindSfx { flip, match, wrong, right, win, over }

void playMindSfx(BuildContext context, MindSfx sfx) {
  final settings = context.read<SettingsService>();
  final SoundEvent event;
  switch (sfx) {
    case MindSfx.flip:
      event = SoundEvent.gameFlip;
    case MindSfx.match:
      event = SoundEvent.gameMatch;
    case MindSfx.wrong:
      event = SoundEvent.gameWrong;
    case MindSfx.right:
      event = SoundEvent.gameCorrect;
    case MindSfx.win:
      event = SoundEvent.gameLevelUp;
    case MindSfx.over:
      event = SoundEvent.gameOver;
  }
  SoundService.instance.play(event, settings: settings);
}
