/// One place for what the app says about itself, so the tour, the Capture
/// screen, the widget, the tray and the README never disagree.
///
/// The idea in one breath: set down any thought, wherever you are, then do
/// something with it.
class AppIdentity {
  AppIdentity._();

  static const String name = 'ThoughtHolder';

  /// Short enough for a logo caption, a store line or a tooltip.
  static const String tagline = 'Set down any thought, anywhere.';

  /// The same idea with the second half: why you set it down.
  static const String promise = 'Set down any thought, anywhere. Then turn it into something done.';

  /// The loop in plain words, in order.
  static const List<String> loop = ['Capture', 'Sort', 'Make it doable', 'Focus', 'Done'];

  /// Shown on the Capture screen, above the mode toggle.
  static const String captureLine = 'Set it down here so you can let it go.';

  /// Under the record button: what speaking here does for you.
  static const String captureVoiceHint = 'Say it out loud and let it go. It waits safely in Unsorted.';

  /// What happens to a thought after it is saved (Capture screen footer).
  static const String captureNext = 'Saved to Unsorted. Sort it and make it doable later.';

  /// The home-screen widget when there is nothing waiting.
  static const String widgetIdle = 'Any thought, anywhere. Tap to set it down.';

  /// Windows tray tooltip.
  static String trayTooltip(String hotkey) => '$name - set down a thought ($hotkey)';
}
