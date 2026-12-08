import 'dart:convert';
import 'dart:io';

/// Offline music: find the songs already on the device, search them, and keep
/// playlists. Pure rules live here so they can be tested without a screen.

const Set<String> audioExtensions = {'mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus', 'wma'};

bool isAudioPath(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot == path.length - 1) return false;
  return audioExtensions.contains(path.substring(dot + 1).toLowerCase());
}

/// "C:\Music\01 - Sunrise_Remix.mp3" -> "Sunrise Remix". Never returns an empty title.
String titleFromPath(String path) {
  final original = path.replaceAll('\\', '/').split('/').last;
  var name = original;
  final dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  name = name.replaceAll('_', ' ');
  // Track numbers like "01 - ", "01. " or "01) ", but not "1999" or "21 Guns".
  name = name.replaceFirst(RegExp(r'^\d{1,3}\s*[-.)]\s*'), '');
  name = name.replaceAll(RegExp(r'\s+'), ' ').trim();
  return name.isEmpty ? original : name;
}

/// The folder a song sits in, used as a quiet second line ("Afrobeats").
String folderOf(String path) {
  final parts = path.replaceAll('\\', '/').split('/');
  return parts.length >= 2 ? parts[parts.length - 2] : '';
}

class MusicTrack {
  final String path;
  final String title;
  const MusicTrack(this.path, this.title);

  factory MusicTrack.fromPath(String path) => MusicTrack(path, titleFromPath(path));

  @override
  bool operator ==(Object other) => other is MusicTrack && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Sorted by title (ignoring case), no duplicates, only audio files.
List<MusicTrack> tracksFromPaths(Iterable<String> paths) {
  final seen = <String>{};
  final out = <MusicTrack>[];
  for (final p in paths) {
    if (!isAudioPath(p) || !seen.add(p)) continue;
    out.add(MusicTrack.fromPath(p));
  }
  out.sort((a, b) {
    final c = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return c != 0 ? c : a.path.compareTo(b.path);
  });
  return out;
}

/// Every word must appear in the title or the folder name. Empty query returns everything.
List<MusicTrack> searchTracks(List<MusicTrack> tracks, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return tracks;
  return tracks.where((t) {
    final hay = '${t.title} ${folderOf(t.path)}'.toLowerCase();
    return words.every(hay.contains);
  }).toList();
}

class MusicPlaylist {
  final String id;
  final String name;
  final List<String> trackPaths;
  const MusicPlaylist({required this.id, required this.name, this.trackPaths = const []});

  MusicPlaylist copyWith({String? name, List<String>? trackPaths}) =>
      MusicPlaylist(id: id, name: name ?? this.name, trackPaths: trackPaths ?? this.trackPaths);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'tracks': trackPaths};

  static MusicPlaylist? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], tracks = j['tracks'];
    if (id is! String || name is! String) return null;
    return MusicPlaylist(
      id: id,
      name: name,
      trackPaths: tracks is List ? tracks.whereType<String>().toList() : const [],
    );
  }
}

/// Adds tracks to the end, skipping any already there.
MusicPlaylist addToPlaylist(MusicPlaylist p, Iterable<String> paths) {
  final have = p.trackPaths.toSet();
  final next = [...p.trackPaths];
  for (final path in paths) {
    if (have.add(path)) next.add(path);
  }
  return p.copyWith(trackPaths: next);
}

MusicPlaylist removeFromPlaylist(MusicPlaylist p, String path) =>
    p.copyWith(trackPaths: p.trackPaths.where((x) => x != path).toList());

/// The playlist's songs that still exist in the library, in playlist order.
/// Songs that were deleted from the device are skipped, never crash the player.
List<MusicTrack> resolvePlaylist(MusicPlaylist p, List<MusicTrack> library) {
  final byPath = {for (final t in library) t.path: t};
  return [for (final path in p.trackPaths) if (byPath[path] != null) byPath[path]!];
}

/// A name that is not empty and not already used (case-insensitive).
String? validatePlaylistName(String raw, Iterable<MusicPlaylist> existing, {String? exceptId}) {
  final name = raw.trim();
  if (name.isEmpty) return 'Give it a name';
  final clash = existing.any((p) => p.id != exceptId && p.name.toLowerCase() == name.toLowerCase());
  return clash ? 'You already have a playlist called that' : null;
}

String encodePlaylists(List<MusicPlaylist> list) => jsonEncode([for (final p in list) p.toJson()]);

List<MusicPlaylist> decodePlaylists(String raw) {
  if (raw.isEmpty) return const [];
  try {
    final j = jsonDecode(raw);
    if (j is! List) return const [];
    return [for (final e in j) if (MusicPlaylist.fromJson(e) != null) MusicPlaylist.fromJson(e)!];
  } catch (_) {
    return const [];
  }
}

String encodePaths(List<String> paths) => jsonEncode(paths);

List<String> decodePaths(String raw) {
  if (raw.isEmpty) return const [];
  try {
    final j = jsonDecode(raw);
    return j is List ? j.whereType<String>().toList() : const [];
  } catch (_) {
    return const [];
  }
}

/// Where songs usually live. Pure so it can be tested.
List<String> defaultMusicRoots({required bool isWindows, required bool isAndroid, Map<String, String> env = const {}}) {
  if (isWindows) {
    final home = env['USERPROFILE'];
    return home == null || home.isEmpty ? const [] : ['$home\\Music', '$home\\Downloads'];
  }
  if (isAndroid) {
    return const [
      '/storage/emulated/0/Music',
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Podcasts',
      '/storage/emulated/0/Audiobooks',
      '/storage/emulated/0/Sounds',
    ];
  }
  final home = env['HOME'];
  return home == null || home.isEmpty ? const [] : ['$home/Music'];
}

/// Finds audio files under [roots]. Unreadable folders are skipped. Stops at [max]
/// so a huge disk cannot freeze the app. Hidden folders and Android/data are ignored.
Future<List<String>> scanForAudio(Iterable<String> roots, {int max = 20000}) async {
  final found = <String>[];
  for (final root in roots) {
    final dir = Directory(root);
    try {
      if (!await dir.exists()) continue;
      await for (final e in dir.list(recursive: true, followLinks: false).handleError((_) {})) {
        if (e is! File) continue;
        final p = e.path;
        final norm = p.replaceAll('\\', '/');
        if (norm.contains('/.') || norm.contains('/Android/data/')) continue;
        if (isAudioPath(p)) {
          found.add(p);
          if (found.length >= max) return found;
        }
      }
    } catch (_) {
      // Skip a root we cannot read.
    }
  }
  return found;
}

/// Index of the next song, or null when the queue ends (and repeat is off).
int? nextIndex(int current, int length, {bool repeat = false}) {
  if (length <= 0) return null;
  if (current + 1 < length) return current + 1;
  return repeat ? 0 : null;
}

/// Index of the previous song; at the start it stays on the first song.
int previousIndex(int current, int length) {
  if (length <= 0) return 0;
  return current <= 0 ? 0 : current - 1;
}
