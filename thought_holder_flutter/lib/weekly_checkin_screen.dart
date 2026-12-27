import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'settings_service.dart';
import 'thought_provider.dart';

class WeeklyCheckinScreen extends StatelessWidget {
  const WeeklyCheckinScreen({super.key});

  bool _done(Map<String, dynamic> t) =>
      (t['done'] as int? ?? 0) == 1 || (t['status'] as String?) == 'completed';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;

    final thoughts = provider.thoughts.where((t) => (t['trashed'] as int? ?? 0) != 1).toList();
    final captured = thoughts.where((t) => ((t['created_at'] as num?)?.toInt() ?? 0) >= weekAgo).length;
    final completed = thoughts.where((t) => _done(t) && ((t['done_at'] as num?)?.toInt() ?? 0) >= weekAgo).length;
    final unsorted = thoughts.where((t) {
      final b = t['bucket'];
      return (b == null || b.toString().trim().isEmpty) && !_done(t);
    }).length;
    final withWhere = thoughts.where((t) {
      final w = (t['where_val'] as String?) ?? 'unset';
      return w != 'unset';
    }).length;
    final whereTaggedThisWeek = thoughts.where((t) {
      final w = (t['where_val'] as String?) ?? 'unset';
      final updated = DateTime.tryParse((t['updated_at'] as String?) ?? '')?.millisecondsSinceEpoch ?? 0;
      return w != 'unset' && updated >= weekAgo;
    }).length;
    final madeDoable = thoughts.where((t) => ((t['action_text'] as String?)?.trim().isNotEmpty ?? false)).length;

    String prompt;
    if (unsorted > 10) {
      prompt = 'Try a 5-minute sort. Small clears feel good.';
    } else if (completed == 0 && captured > 0) {
      prompt = 'Pick one small next action. Two minutes counts.';
    } else {
      prompt = 'Keep it light: pick one thing for Now.';
    }

    Widget stat(String label, String value) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: appFont(color: colors.gold, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(label, style: appFont(color: colors.mute, fontSize: 13)),
          ]),
        );

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(backgroundColor: colors.bg, iconTheme: IconThemeData(color: colors.text),
        title: Text('Weekly check-in', style: appFont(color: colors.text, fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('A gentle look at your last 7 days. Local only.', style: appFont(color: colors.mute, fontSize: 14)),
          const SizedBox(height: 16),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.5,
            children: [
              stat('Captured', '$captured'),
              stat('Completed', '$completed'),
              stat('Still unsorted', '$unsorted'),
              stat('Made doable', '$madeDoable'),
            ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Where tags', style: appFont(color: colors.text, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('$withWhere items have a Where tag ($whereTaggedThisWeek updated this week).', style: appFont(color: colors.mute, fontSize: 13)),
              const SizedBox(height: 6),
              Text('Suggestion accepts/changes: ${settings.whereAcceptCount}/${settings.whereChangeCount} (local).',
                  style: appFont(color: colors.mute, fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: colors.goldBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.gold.withValues(alpha: 0.35))),
            child: Text(prompt, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
