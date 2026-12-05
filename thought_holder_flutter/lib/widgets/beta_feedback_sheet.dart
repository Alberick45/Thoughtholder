import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_theme.dart';
import '../services/app_update_service.dart';
import '../services/beta_feedback.dart';
import '../settings_service.dart';

/// Where beta testers say how the app feels. Reachable from
/// Settings > Updates & data safety while "Get beta versions" is on.
class BetaFeedbackSheet extends StatefulWidget {
  final AppColors colors;
  const BetaFeedbackSheet({super.key, required this.colors});

  static Future<void> show(BuildContext context, AppColors colors) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => BetaFeedbackSheet(colors: colors),
    );
  }

  @override
  State<BetaFeedbackSheet> createState() => _BetaFeedbackSheetState();
}

class _BetaFeedbackSheetState extends State<BetaFeedbackSheet> {
  final _text = TextEditingController();
  BetaMood? _mood;
  BetaArea _area = BetaArea.other;
  String _status = '';

  AppColors get c => widget.colors;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<BetaFeedback> _build() async {
    final v = await AppUpdateService.instance.getInstalledVersion();
    return BetaFeedback(
      mood: _mood!,
      area: _area,
      message: _text.text,
      appVersion: v.versionName,
      build: v.buildNumber,
      platform: Platform.operatingSystem,
      createdAt: DateTime.now(),
    );
  }

  Future<void> _send() async {
    if (!BetaFeedback.canSend(mood: _mood)) return;
    final settings = context.read<SettingsService>();
    final fb = await _build();
    // Keep a copy first so a failed send never loses the note.
    final saved = BetaFeedbackStore.add(BetaFeedbackStore.decode(settings.betaFeedbackJson), fb);
    await settings.setBetaFeedbackJson(BetaFeedbackStore.encode(saved));

    final mail = fb.toMailto();
    var opened = false;
    if (mail != null) {
      try {
        opened = await launchUrl(mail);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: fb.toPlainText()));
    }
    if (!mounted) return;
    setState(() {
      _status = opened
          ? 'Opened your email app. Press send there to finish.'
          : 'Copied. Paste it to the team to finish.';
      _mood = null;
      _text.clear();
    });
  }

  Future<void> _copy() async {
    if (!BetaFeedback.canSend(mood: _mood)) return;
    final fb = await _build();
    await Clipboard.setData(ClipboardData(text: fb.toPlainText()));
    if (!mounted) return;
    setState(() => _status = 'Copied to your clipboard.');
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: c.gold.withValues(alpha: 0.25),
      labelStyle: TextStyle(color: c.text, fontSize: 13),
      side: BorderSide(color: selected ? c.gold : c.line),
      backgroundColor: c.card,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = BetaFeedback.canSend(mood: _mood);
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + viewInsets),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How does the app feel?', style: TextStyle(color: c.text, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'You are testing a beta. One tap is enough; words help.',
                style: TextStyle(color: c.mute, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in BetaMood.values) _chip(m.label, _mood == m, () => setState(() => _mood = m)),
              ]),
              const SizedBox(height: 16),
              Text('WHERE?', style: TextStyle(color: c.gold, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in BetaArea.values) _chip(a.label, _area == a, () => setState(() => _area = a)),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: _text,
                maxLines: 4,
                maxLength: BetaFeedbackConfig.maxMessageLength,
                style: TextStyle(color: c.text),
                decoration: InputDecoration(
                  hintText: 'What happened, or what did you expect? (optional)',
                  hintStyle: TextStyle(color: c.mute),
                  filled: true,
                  fillColor: c.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.line)),
                ),
              ),
              Text(
                'Only this note, the app version and your device type are sent. Your thoughts are never attached.',
                style: TextStyle(color: c.mute, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton(
                    onPressed: ready ? _send : null,
                    child: const Text('Send to the team'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(onPressed: ready ? _copy : null, child: const Text('Copy')),
              ]),
              // Reserved space so the buttons never jump when the message appears.
              SizedBox(
                height: 36,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_status, style: TextStyle(color: c.gold, fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
