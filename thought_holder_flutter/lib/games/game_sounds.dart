import '../settings_service.dart';
import '../sound_service.dart';

/// Sound effects used by the arcade games. All sound calls live here so they
/// can be remapped to dedicated SoundEvent values in one place.
enum GameSfx { move, lineClear, crash, over, levelUp, coin }

class GameSounds {
  static void play(GameSfx sfx, SettingsService settings) {
    final SoundEvent event;
    switch (sfx) {
      case GameSfx.move:
        event = SoundEvent.gameMove;
      case GameSfx.lineClear:
        event = SoundEvent.gameLineClear;
      case GameSfx.crash:
        event = SoundEvent.gameCrash;
      case GameSfx.over:
        event = SoundEvent.gameOver;
      case GameSfx.levelUp:
        event = SoundEvent.gameLevelUp;
      case GameSfx.coin:
        event = SoundEvent.gameCoin;
    }
    try {
      SoundService.instance.play(event, settings: settings);
    } catch (_) {}
  }
}
