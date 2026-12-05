import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_theme.dart';
import '../settings_service.dart';

/// Turns whatever was pasted into a link we can open, or null if it is not one.
/// Accepts "open.spotify.com/...", "https://...", and spotify: links.
String? normalizePlaylistUrl(String raw) {
  final s = raw.trim();
  if (s.isEmpty || s.contains(RegExp(r'\s'))) return null;
  if (s.startsWith('spotify:')) return s;
  final withScheme = RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(s) ? s : 'https://$s';
  final u = Uri.tryParse(withScheme);
  if (u == null || !(u.scheme == 'http' || u.scheme == 'https') || !u.host.contains('.')) return null;
  return withScheme;
}

/// Opens the person's own playlist in their music app or browser. We do not
/// play audio ourselves: their app, their music, their account.
class MusicLauncher {
  static Future<void> play(BuildContext context, AppColors colors) async {
    final settings = context.read<SettingsService>();
    final url = normalizePlaylistUrl(settings.playlistUrl);
    if (url == null) {
      await change(context, colors, thenPlay: true);
      return;
    }
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open your playlist. Hold the music note to change the link.')),
      );
    }
  }

  static Future<void> change(BuildContext context, AppColors colors, {bool thenPlay = false}) async {
    final settings = context.read<SettingsService>();
    final ctrl = TextEditingController(text: settings.playlistUrl);
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: colors.card,
          title: Text('Your focus music', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Paste a link to a playlist from Spotify, YouTube Music, Apple Music or anywhere. '
              'The music note in Focus will open it, so you can start music without leaving the flow.',
              style: appFont(color: colors.mute, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              style: appFont(color: colors.text),
              decoration: InputDecoration(
                hintText: 'https://open.spotify.com/playlist/...',
                errorText: error,
                filled: true,
                fillColor: colors.bg,
              ),
            ),
          ]),
          actions: [
            if (settings.playlistUrl.isNotEmpty)
              TextButton(
                onPressed: () async {
                  await settings.setPlaylistUrl('');
                  if (ctx.mounted) Navigator.pop(ctx, false);
                },
                child: const Text('Remove'),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final ok = normalizePlaylistUrl(ctrl.text);
                if (ok == null) {
                  setD(() => error = 'That does not look like a link');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final link = normalizePlaylistUrl(ctrl.text);
    ctrl.dispose();
    if (saved == true && link != null) {
      await settings.setPlaylistUrl(link);
      if (thenPlay && context.mounted) await play(context, colors);
    }
  }
}
