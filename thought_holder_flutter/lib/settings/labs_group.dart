import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../settings_service.dart';

class LabsGroupScreen extends StatelessWidget {
  const LabsGroupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(backgroundColor: colors.bg, elevation: 0, title: const Text('Labs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Labs (experiments)', style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Shows optional experiments like brain games, hearts, and levels. Off keeps ThoughtHolder simple. Your saved progress stays safe either way.',
                      style: appFont(color: colors.mute, fontSize: 13, height: 1.35),
                    ),
                  ),
                  value: settings.labsEnabled,
                  activeThumbColor: colors.gold,
                  onChanged: (v) => settings.setLabsEnabled(v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('New Library', style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Board, Inbox and Browse, with five kinds: Project, Everyday, Idea, Reference, Archive. Switch off any time; your ideas stay as they are.',
                      style: appFont(color: colors.mute, fontSize: 13, height: 1.35),
                    ),
                  ),
                  value: settings.newLibrary,
                  activeThumbColor: colors.gold,
                  onChanged: (v) => settings.setNewLibrary(v),
                ),
                const SizedBox(height: 10),
                Text(
                  'When Labs is off: no games tab, no hearts/levels prompts. Sorting still works the same.',
                  style: appFont(color: colors.mute, fontSize: 13, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
