import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'music_library.dart';

/// Plays songs from the device, one queue at a time. Separate from the UI sounds.
/// The audio engine is created on first use, so opening the app costs nothing.
class MusicPlayerService extends ChangeNotifier {
  MusicPlayerService._();
  static final MusicPlayerService instance = MusicPlayerService._();

  AudioPlayer? _player;
  StreamSubscription<void>? _doneSub;
  List<MusicTrack> _queue = const [];
  int _index = 0;
  bool _playing = false;
  bool _repeat = true;
  String? _error;

  List<MusicTrack> get queue => _queue;
  int get index => _index;
  bool get hasQueue => _queue.isNotEmpty;
  MusicTrack? get current => _queue.isEmpty ? null : _queue[_index.clamp(0, _queue.length - 1)];
  bool get isPlaying => _playing;
  bool get repeat => _repeat;
  String? get error => _error;

  AudioPlayer _ensure() {
    var p = _player;
    if (p == null) {
      p = AudioPlayer();
      _player = p;
      _doneSub = p.onPlayerComplete.listen((_) => next());
    }
    return p;
  }

  /// Starts [tracks] from [start]. Missing files are skipped, never fatal.
  Future<void> playQueue(List<MusicTrack> tracks, {int start = 0}) async {
    if (tracks.isEmpty) return;
    _queue = List.unmodifiable(tracks);
    _index = start.clamp(0, tracks.length - 1);
    await _playCurrent();
  }

  Future<void> _playCurrent({int skipped = 0}) async {
    final t = current;
    if (t == null) return;
    _error = null;
    if (!File(t.path).existsSync()) {
      _error = '"${t.title}" is no longer on this device';
      notifyListeners();
      if (skipped >= _queue.length) {
        _playing = false;
        notifyListeners();
        return;
      }
      final n = nextIndex(_index, _queue.length, repeat: _repeat);
      if (n == null) {
        _playing = false;
        notifyListeners();
        return;
      }
      _index = n;
      return _playCurrent(skipped: skipped + 1);
    }
    try {
      await _ensure().play(DeviceFileSource(t.path));
      _playing = true;
    } catch (_) {
      _playing = false;
      _error = 'Could not play "${t.title}"';
    }
    notifyListeners();
  }

  Future<void> toggle() async {
    final p = _player;
    if (p == null || !hasQueue) return;
    if (_playing) {
      await p.pause();
      _playing = false;
    } else {
      await p.resume();
      _playing = true;
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (!hasQueue) return;
    final n = nextIndex(_index, _queue.length, repeat: _repeat);
    if (n == null) {
      await stop();
      return;
    }
    _index = n;
    await _playCurrent();
  }

  Future<void> previous() async {
    if (!hasQueue) return;
    _index = previousIndex(_index, _queue.length);
    await _playCurrent();
  }

  void setRepeat(bool v) {
    _repeat = v;
    notifyListeners();
  }

  Future<void> stop() async {
    await _player?.stop();
    _playing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _doneSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
