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

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<String>? _logSub;
  StreamSubscription<Duration>? _posSub;
  Timer? _watchdog;
  bool _heardSound = false; // the position moved: audio really started
  int _failedInARow = 0;

  /// How long a song may take to start before we say it cannot be played.
  static const Duration startTimeout = Duration(seconds: 5);

  AudioPlayer _ensure() {
    var p = _player;
    if (p == null) {
      p = AudioPlayer();
      _player = p;
      _doneSub = p.onPlayerComplete.listen((_) => next());
      // Follow what the engine really does, so "playing" is never just a hope.
      _stateSub = p.onPlayerStateChanged.listen((s) {
        final now = s == PlayerState.playing;
        if (now != _playing && s != PlayerState.completed) {
          _playing = now;
          notifyListeners();
        }
      });
      _posSub = p.onPositionChanged.listen((pos) {
        if (pos > Duration.zero && !_heardSound) {
          _heardSound = true;
          _failedInARow = 0;
          _watchdog?.cancel();
        }
      });
      // Playback problems after the file opened (an unsupported codec, say) arrive here as errors.
      _logSub = p.onLog.listen((_) {}, onError: (Object e) => _songFailed('${current?.title ?? 'This song'} could not be played: $e'));
    }
    return p;
  }

  /// A song did not play. Say so plainly, and move on to the next one rather than sit silent.
  void _songFailed(String message) {
    _watchdog?.cancel();
    final t = current;
    _error = t == null ? message : 'No sound from "${t.title}" (${_ext(t.path)}). This phone could not play it.';
    _playing = false;
    _failedInARow++;
    notifyListeners();
    if (_failedInARow < _queue.length) {
      final n = nextIndex(_index, _queue.length, repeat: _repeat);
      if (n != null) {
        _index = n;
        unawaited(_playCurrent(keepError: true));
        return;
      }
    }
    unawaited(_player?.stop());
  }

  static String _ext(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? 'unknown type' : path.substring(dot + 1).toLowerCase();
  }

  /// Starts [tracks] from [start]. Missing files are skipped, never fatal.
  Future<void> playQueue(List<MusicTrack> tracks, {int start = 0}) async {
    if (tracks.isEmpty) return;
    _queue = List.unmodifiable(tracks);
    _index = start.clamp(0, tracks.length - 1);
    await _playCurrent();
  }

  Future<void> _playCurrent({int skipped = 0, bool keepError = false}) async {
    final t = current;
    if (t == null) return;
    if (!keepError) {
      _error = null;
      _failedInARow = 0;
    }
    _heardSound = false;
    _watchdog?.cancel();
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
      // Asked to play is not the same as playing: if the position never moves, the song is silent.
      _watchdog = Timer(startTimeout, () async {
        if (_heardSound || !_playing) return;
        Duration? pos;
        try {
          pos = await _player?.getCurrentPosition();
        } catch (_) {}
        if (pos != null && pos > Duration.zero) {
          _heardSound = true; // the events were missed, but the song is moving
          return;
        }
        if (!_heardSound && _playing) _songFailed('silent');
      });
    } catch (_) {
      _songFailed('open failed');
      return;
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
    _watchdog?.cancel();
    await _player?.stop();
    _playing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _stateSub?.cancel();
    _logSub?.cancel();
    _posSub?.cancel();
    _doneSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
