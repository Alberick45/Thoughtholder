import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/services/music_library.dart';

void main() {
  test('only audio files count, case does not matter', () {
    expect(isAudioPath('a/b/Song.MP3'), isTrue);
    expect(isAudioPath('x.flac'), isTrue);
    expect(isAudioPath('notes.txt'), isFalse);
    expect(isAudioPath('noextension'), isFalse);
    expect(isAudioPath('ends.'), isFalse);
  });

  test('titles come from the file name without track numbers', () {
    expect(titleFromPath(r'C:\Music\01 - Sunrise_Remix.mp3'), 'Sunrise Remix');
    expect(titleFromPath('/m/07. Calm Down.m4a'), 'Calm Down');
    expect(titleFromPath('/m/1999.mp3'), '1999');
    expect(titleFromPath('/m/21 Guns.mp3'), '21 Guns');
    expect(titleFromPath('/m/01 - .mp3'), isNotEmpty);
    expect(folderOf(r'C:\Music\Afrobeats\a.mp3'), 'Afrobeats');
  });

  test('library is sorted, deduped and audio-only', () {
    final t = tracksFromPaths(['/m/b.mp3', '/m/A.mp3', '/m/b.mp3', '/m/readme.txt']);
    expect(t.map((x) => x.title), ['A', 'b']);
  });

  test('search needs every word and also looks at the folder', () {
    final t = tracksFromPaths(['/m/Chill/Sunrise Song.mp3', '/m/Gym/Sunrise Run.mp3', '/m/Gym/Beast.mp3']);
    expect(searchTracks(t, 'sunrise').length, 2);
    expect(searchTracks(t, 'sunrise gym').map((x) => x.title), ['Sunrise Run']);
    expect(searchTracks(t, '  ').length, 3);
    expect(searchTracks(t, 'nothing'), isEmpty);
  });

  test('playlists add without duplicates, remove, and skip deleted songs', () {
    final lib = tracksFromPaths(['/m/a.mp3', '/m/b.mp3']);
    var p = const MusicPlaylist(id: '1', name: 'Focus');
    p = addToPlaylist(p, ['/m/b.mp3', '/m/a.mp3', '/m/b.mp3']);
    expect(p.trackPaths, ['/m/b.mp3', '/m/a.mp3']);
    p = addToPlaylist(p, ['/m/gone.mp3']);
    expect(resolvePlaylist(p, lib).map((x) => x.title), ['b', 'a']); // gone.mp3 skipped
    p = removeFromPlaylist(p, '/m/b.mp3');
    expect(p.trackPaths, ['/m/a.mp3', '/m/gone.mp3']);
  });

  test('playlist names must be new and not empty', () {
    final ex = [const MusicPlaylist(id: '1', name: 'Focus')];
    expect(validatePlaylistName('', ex), isNotNull);
    expect(validatePlaylistName('focus', ex), isNotNull);
    expect(validatePlaylistName('focus', ex, exceptId: '1'), isNull);
    expect(validatePlaylistName('Gym', ex), isNull);
  });

  test('saved playlists and paths survive bad data', () {
    final p = [const MusicPlaylist(id: '1', name: 'A', trackPaths: ['/x.mp3'])];
    final back = decodePlaylists(encodePlaylists(p));
    expect(back.single.name, 'A');
    expect(back.single.trackPaths, ['/x.mp3']);
    expect(decodePlaylists('not json'), isEmpty);
    expect(decodePlaylists('{"a":1}'), isEmpty);
    expect(decodePaths('[1,"/a.mp3"]'), ['/a.mp3']);
    expect(decodePaths(''), isEmpty);
  });

  test('queue moves forward, repeats, and stops at the start going back', () {
    expect(nextIndex(0, 3), 1);
    expect(nextIndex(2, 3), isNull);
    expect(nextIndex(2, 3, repeat: true), 0);
    expect(nextIndex(0, 0), isNull);
    expect(previousIndex(0, 3), 0);
    expect(previousIndex(2, 3), 1);
  });

  test('default folders per platform', () {
    expect(defaultMusicRoots(isWindows: true, isAndroid: false, env: {'USERPROFILE': r'C:\Users\A'}),
        [r'C:\Users\A\Music', r'C:\Users\A\Downloads']);
    expect(defaultMusicRoots(isWindows: false, isAndroid: true), contains('/storage/emulated/0/Music'));
    expect(defaultMusicRoots(isWindows: false, isAndroid: true), containsAll(['/storage/emulated/0/Podcasts', '/storage/emulated/0/Audiobooks']));
    expect(defaultMusicRoots(isWindows: true, isAndroid: false), isEmpty);
  });

  test('scan finds audio in nested folders and skips hidden ones', () async {
    final dir = await Directory.systemTemp.createTemp('music_scan_test');
    try {
      await Directory('${dir.path}/Album/Disc1').create(recursive: true);
      await Directory('${dir.path}/.hidden').create();
      await File('${dir.path}/Album/Disc1/one.mp3').writeAsString('x');
      await File('${dir.path}/two.wav').writeAsString('x');
      await File('${dir.path}/note.txt').writeAsString('x');
      await File('${dir.path}/.hidden/secret.mp3').writeAsString('x');
      final found = await scanForAudio([dir.path, '${dir.path}/does_not_exist']);
      expect(found.map((p) => p.split(RegExp(r'[\\/]')).last).toSet(), {'one.mp3', 'two.wav'});
      expect((await scanForAudio([dir.path], max: 1)).length, 1);
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
