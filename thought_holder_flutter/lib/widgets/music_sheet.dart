import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/music_launcher.dart';
import '../services/music_library.dart';
import '../services/music_player_service.dart';
import '../settings_service.dart';

/// "Your music": songs already on the device, playlists, and a small player.
/// Opened from the quiet music note in Focus. Nothing here needs the internet.
class MusicSheet extends StatefulWidget {
  final AppColors colors;
  const MusicSheet({super.key, required this.colors});

  static Future<void> show(BuildContext context, AppColors colors) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.bg,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      builder: (_) => MusicSheet(colors: colors),
    );
  }

  @override
  State<MusicSheet> createState() => _MusicSheetState();
}

class _MusicSheetState extends State<MusicSheet> {
  final _player = MusicPlayerService.instance;
  final _search = TextEditingController();
  List<MusicTrack> _tracks = [];
  List<MusicPlaylist> _playlists = [];
  int _tab = 0; // 0 songs, 1 playlists
  bool _selecting = false;
  final Set<String> _selected = {};
  String? _openPlaylistId;
  String? _addTargetId; // when adding songs straight into one playlist
  bool _scanning = false;
  String _status = '';

  AppColors get c => widget.colors;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsService>();
    _tracks = tracksFromPaths(decodePaths(s.musicLibraryJson));
    _playlists = decodePlaylists(s.musicPlaylistsJson);
    _player.addListener(_onPlayer);
  }

  void _onPlayer() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _search.dispose();
    super.dispose();
  }

  // ---- library -----------------------------------------------------------

  Future<bool> _ensurePermission() async {
    if (!Platform.isAndroid) return true;
    var st = await Permission.audio.request();
    if (st.isGranted) return true;
    st = await Permission.storage.request();
    return st.isGranted;
  }

  Future<void> _scan(List<String> roots) async {
    if (_scanning) return;
    final settings = context.read<SettingsService>();
    if (roots.isEmpty) {
      setState(() => _status = 'No music folder found. Use Add folder.');
      return;
    }
    if (!await _ensurePermission()) {
      if (mounted) setState(() => _status = 'Allow access to music in your phone settings, then try again.');
      return;
    }
    setState(() {
      _scanning = true;
      _status = 'Looking for songs...';
    });
    final found = await scanForAudio(roots);
    final merged = tracksFromPaths([..._tracks.map((t) => t.path), ...found]);
    final folders = {...decodePaths(settings.musicFoldersJson), ...roots}.toList();
    await settings.setMusicLibraryJson(encodePaths(merged.map((t) => t.path).toList()));
    await settings.setMusicFoldersJson(encodePaths(folders));
    if (!mounted) return;
    setState(() {
      _tracks = merged;
      _scanning = false;
      final where = roots.map((r) => r.replaceAll('\\', '/').split('/').last).toSet().join(', ');
      _status = found.isEmpty
          ? 'No songs in: $where. Use Add folder for another place.'
          : 'Found ${found.length} in: $where. ${merged.length} in your library.';
    });
  }

  List<String> _scanRoots() {
    final saved = decodePaths(context.read<SettingsService>().musicFoldersJson);
    final defaults = defaultMusicRoots(
      isWindows: Platform.isWindows,
      isAndroid: Platform.isAndroid,
      env: Platform.environment,
    );
    // A memory card shows up as its own folder under /storage, with its own Music folder.
    final cards = <String>[];
    if (Platform.isAndroid) {
      try {
        for (final e in Directory('/storage').listSync(followLinks: false)) {
          final name = e.path.split('/').last;
          if (name == 'emulated' || name == 'self') continue;
          cards.add('${e.path}/Music');
        }
      } catch (_) {}
    }
    return {...defaults, ...cards, ...saved}.toList();
  }

  Future<void> _addFolder() async {
    final dir = await FilePicker.getDirectoryPath();
    if (dir == null) return;
    await _scan([dir]);
  }

  Future<void> _clearLibrary() async {
    final settings = context.read<SettingsService>();
    await settings.setMusicLibraryJson('');
    await settings.setMusicFoldersJson('');
    if (!mounted) return;
    setState(() {
      _tracks = [];
      _selected.clear();
      _status = 'Library cleared. Your playlists are kept.';
    });
  }

  // ---- playlists ---------------------------------------------------------

  Future<void> _savePlaylists(List<MusicPlaylist> next) async {
    setState(() => _playlists = next);
    await context.read<SettingsService>().setMusicPlaylistsJson(encodePlaylists(next));
  }

  Future<String?> _askName({String initial = '', String? exceptId}) {
    final ctrl = TextEditingController(text: initial);
    String? error;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: c.card,
          title: Text('Playlist name', style: appFont(color: c.text, fontWeight: FontWeight.w800)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: appFont(color: c.text),
            decoration: InputDecoration(hintText: 'e.g. Focus, Gym, Calm', errorText: error, filled: true, fillColor: c.bg),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final err = validatePlaylistName(ctrl.text, _playlists, exceptId: exceptId);
                if (err != null) {
                  setD(() => error = err);
                  return;
                }
                Navigator.pop(ctx, ctrl.text.trim());
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<MusicPlaylist?> _createPlaylist() async {
    final name = await _askName();
    if (name == null) return null;
    final p = MusicPlaylist(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name);
    await _savePlaylists([..._playlists, p]);
    return p;
  }

  Future<void> _addSelectedToPlaylist() async {
    if (_selected.isEmpty) return;
    MusicPlaylist? target = _addTargetId == null ? null : _playlists.where((p) => p.id == _addTargetId).firstOrNull;
    target ??= await _pickPlaylist();
    if (target == null) return;
    final updated = addToPlaylist(target, _selected);
    await _savePlaylists([for (final p in _playlists) p.id == updated.id ? updated : p]);
    if (!mounted) return;
    final n = _selected.length;
    setState(() {
      _status = 'Added $n to "${updated.name}".';
      _selected.clear();
      _selecting = false;
      if (_addTargetId != null) {
        _tab = 1;
        _openPlaylistId = _addTargetId;
        _addTargetId = null;
      }
    });
  }

  Future<MusicPlaylist?> _pickPlaylist() {
    return showDialog<MusicPlaylist>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: c.card,
        title: Text('Add to which playlist?', style: appFont(color: c.text, fontWeight: FontWeight.w800)),
        children: [
          for (final p in _playlists)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text('${p.name}  (${p.trackPaths.length})', style: appFont(color: c.text)),
            ),
          SimpleDialogOption(
            onPressed: () async {
              final created = await _createPlaylist();
              if (ctx.mounted) Navigator.pop(ctx, created);
            },
            child: Text('+ New playlist', style: appFont(color: c.gold, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Future<void> _playPlaylist(MusicPlaylist p) async {
    final list = resolvePlaylist(p, _tracks);
    if (list.isEmpty) {
      setState(() => _status = 'Nothing to play yet. Add songs to "${p.name}" first.');
      return;
    }
    await _player.playQueue(list);
  }

  // ---- build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(children: [
          Row(children: [
            Icon(Icons.music_note, color: c.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Your music', style: appFont(color: c.text, fontSize: 20, fontWeight: FontWeight.w800))),
            IconButton(icon: Icon(Icons.close, color: c.mute), tooltip: 'Close', onPressed: () => Navigator.pop(context)),
          ]),
          _nowPlaying(),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _scanning ? null : () => _scan(_scanRoots()),
              icon: Icon(Icons.search, size: 18, color: _scanning ? c.mute : c.gold),
              label: Text(_scanning ? 'Scanning...' : 'Scan this device', style: appFont(color: c.text, fontSize: 13)),
            ),
            OutlinedButton.icon(
              onPressed: _scanning ? null : _addFolder,
              icon: Icon(Icons.create_new_folder_outlined, size: 18, color: c.gold),
              label: Text('Add folder', style: appFont(color: c.text, fontSize: 13)),
            ),
            TextButton(
              onPressed: () => MusicLauncher.play(context, c),
              child: Text('Use my playlist link instead', style: appFont(color: c.mute, fontSize: 12)),
            ),
          ]),
          SizedBox(
            height: 28,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(_status, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: c.mute, fontSize: 12)),
            ),
          ),
          Row(children: [
            _tabButton('Songs (${_tracks.length})', 0),
            const SizedBox(width: 8),
            _tabButton('Playlists (${_playlists.length})', 1),
          ]),
          const SizedBox(height: 8),
          Expanded(child: _tab == 0 ? _songsTab() : _playlistsTab()),
        ]),
      ),
    );
  }

  Widget _tabButton(String label, int i) {
    final on = _tab == i;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _tab = i;
          if (i == 1) _selecting = false;
        }),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? c.goldBg : c.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? c.gold : c.line),
          ),
          child: Text(label, style: appFont(color: on ? c.gold : c.mute, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
    );
  }

  Widget _nowPlaying() {
    final t = _player.current;
    final has = _player.hasQueue;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.line)),
      child: Row(children: [
        const SizedBox(width: 6),
        Icon(_player.isPlaying ? Icons.graphic_eq : Icons.music_note_outlined, color: has ? c.gold : c.mute),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t?.title ?? 'Nothing playing', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: appFont(color: has ? c.text : c.mute, fontWeight: FontWeight.w700, fontSize: 14)),
            Text(_player.error ?? (has ? 'Song ${_player.index + 1} of ${_player.queue.length}' : 'Pick a song or a playlist'),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: appFont(color: _player.error != null ? c.bad : c.mute, fontSize: 12)),
          ]),
        ),
        IconButton(
          tooltip: 'Previous song',
          onPressed: has ? _player.previous : null,
          icon: Icon(Icons.skip_previous, color: has ? c.text : c.mute.withValues(alpha: .4)),
        ),
        IconButton(
          tooltip: _player.isPlaying ? 'Pause' : 'Play',
          onPressed: has ? _player.toggle : null,
          icon: Icon(_player.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
              size: 34, color: has ? c.gold : c.mute.withValues(alpha: .4)),
        ),
        IconButton(
          tooltip: 'Next song',
          onPressed: has ? _player.next : null,
          icon: Icon(Icons.skip_next, color: has ? c.text : c.mute.withValues(alpha: .4)),
        ),
        IconButton(
          tooltip: 'Stop',
          onPressed: has && _player.isPlaying ? _player.stop : null,
          icon: Icon(Icons.stop, color: has && _player.isPlaying ? c.text : c.mute.withValues(alpha: .4)),
        ),
      ]),
    );
  }

  // ---- songs tab ---------------------------------------------------------

  Widget _songsTab() {
    final shown = searchTracks(_tracks, _search.text);
    final targetName = _addTargetId == null ? null : _playlists.where((p) => p.id == _addTargetId).firstOrNull?.name;
    return Column(children: [
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        style: appFont(color: c.text),
        decoration: InputDecoration(
          hintText: 'Search songs by any word',
          prefixIcon: Icon(Icons.search, color: c.mute),
          filled: true,
          fillColor: c.card,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.line)),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 44,
        child: Row(children: [
          FilterChip(
            label: Text(_selecting ? 'Choosing songs' : 'Choose songs'),
            selected: _selecting,
            onSelected: (v) => setState(() {
              _selecting = v;
              if (!v) {
                _selected.clear();
                _addTargetId = null;
              }
            }),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: _selecting
                  ? FilledButton(
                      onPressed: _selected.isEmpty ? null : _addSelectedToPlaylist,
                      child: Text(targetName != null ? 'Add ${_selected.length} to $targetName' : 'Add ${_selected.length} to a playlist'),
                    )
                  : TextButton.icon(
                      onPressed: shown.isEmpty ? null : () => _player.playQueue(shown),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(_search.text.trim().isEmpty ? 'Play all' : 'Play these'),
                    ),
            ),
          ),
        ]),
      ),
      Expanded(
        child: shown.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _tracks.isEmpty
                        ? 'No songs yet.\nTap "Scan this device" to find the music already on it, or "Add folder" to pick where yours lives.'
                        : 'No song matches that.',
                    textAlign: TextAlign.center,
                    style: appFont(color: c.mute, height: 1.4),
                  ),
                ),
              )
            : ListView.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final t = shown[i];
                  final isNow = _player.current == t && _player.isPlaying;
                  final picked = _selected.contains(t.path);
                  return ListTile(
                    dense: true,
                    leading: _selecting
                        ? Icon(picked ? Icons.check_box : Icons.check_box_outline_blank, color: picked ? c.gold : c.mute)
                        : Icon(isNow ? Icons.graphic_eq : Icons.play_arrow, color: isNow ? c.gold : c.mute),
                    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: c.text, fontWeight: FontWeight.w600)),
                    subtitle: Text(folderOf(t.path), maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: c.mute, fontSize: 12)),
                    onTap: () {
                      if (_selecting) {
                        setState(() => picked ? _selected.remove(t.path) : _selected.add(t.path));
                      } else {
                        _player.playQueue(shown, start: i);
                      }
                    },
                  );
                },
              ),
      ),
      if (_tracks.isNotEmpty)
        TextButton(
          onPressed: _clearLibrary,
          child: Text('Clear song list (playlists are kept)', style: appFont(color: c.mute, fontSize: 12)),
        ),
    ]);
  }

  // ---- playlists tab -----------------------------------------------------

  Widget _playlistsTab() {
    final open = _openPlaylistId == null ? null : _playlists.where((p) => p.id == _openPlaylistId).firstOrNull;
    if (open != null) return _playlistDetail(open);
    return Column(children: [
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(onPressed: _createPlaylist, icon: const Icon(Icons.add), label: const Text('New playlist')),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: _playlists.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No playlists yet.\nMake one, then in Songs tap "Choose songs" to fill it.',
                    textAlign: TextAlign.center,
                    style: appFont(color: c.mute, height: 1.4),
                  ),
                ),
              )
            : ListView(children: [
                for (final p in _playlists)
                  ListTile(
                    leading: Icon(Icons.queue_music, color: c.gold),
                    title: Text(p.name, style: appFont(color: c.text, fontWeight: FontWeight.w700)),
                    subtitle: Text('${resolvePlaylist(p, _tracks).length} songs', style: appFont(color: c.mute, fontSize: 12)),
                    onTap: () => setState(() => _openPlaylistId = p.id),
                    trailing: IconButton(
                      tooltip: 'Play ${p.name}',
                      icon: Icon(Icons.play_circle_fill, color: c.gold, size: 30),
                      onPressed: () => _playPlaylist(p),
                    ),
                  ),
              ]),
      ),
    ]);
  }

  Widget _playlistDetail(MusicPlaylist p) {
    final songs = resolvePlaylist(p, _tracks);
    final missing = p.trackPaths.length - songs.length;
    return Column(children: [
      SizedBox(
        height: 48,
        child: Row(children: [
          IconButton(icon: Icon(Icons.arrow_back, color: c.text), tooltip: 'Back to playlists', onPressed: () => setState(() => _openPlaylistId = null)),
          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: c.text, fontSize: 17, fontWeight: FontWeight.w800))),
          PopupMenuButton<String>(
            iconColor: c.mute,
            onSelected: (v) async {
              if (v == 'rename') {
                final n = await _askName(initial: p.name, exceptId: p.id);
                if (n != null) await _savePlaylists([for (final x in _playlists) x.id == p.id ? x.copyWith(name: n) : x]);
              } else if (v == 'delete') {
                await _savePlaylists(_playlists.where((x) => x.id != p.id).toList());
                if (mounted) setState(() => _openPlaylistId = null);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
            ],
          ),
        ]),
      ),
      SizedBox(
        height: 44,
        child: Row(children: [
          FilledButton.icon(
            onPressed: songs.isEmpty ? null : () => _playPlaylist(p),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play'),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _tab = 0;
              _selecting = true;
              _selected.clear();
              _addTargetId = p.id;
            }),
            icon: Icon(Icons.add, color: c.gold),
            label: Text('Add songs', style: appFont(color: c.text)),
          ),
        ]),
      ),
      if (missing > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('$missing song${missing == 1 ? '' : 's'} no longer in your list (scan again to bring them back).',
              style: appFont(color: c.mute, fontSize: 12)),
        ),
      Expanded(
        child: songs.isEmpty
            ? Center(child: Text('Empty. Tap "Add songs".', style: appFont(color: c.mute)))
            : ListView.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) => ListTile(
                  dense: true,
                  leading: Text('${i + 1}', style: appFont(color: c.mute)),
                  title: Text(songs[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: c.text, fontWeight: FontWeight.w600)),
                  onTap: () => _player.playQueue(songs, start: i),
                  trailing: IconButton(
                    tooltip: 'Remove from playlist',
                    icon: Icon(Icons.remove_circle_outline, color: c.mute),
                    onPressed: () => _savePlaylists([for (final x in _playlists) x.id == p.id ? removeFromPlaylist(x, songs[i].path) : x]),
                  ),
                ),
              ),
      ),
    ]);
  }
}
