import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_theme.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import '../utils/bucket_kind.dart';
import 'kinds.dart';

class TidyBucketsScreen extends StatefulWidget {
  const TidyBucketsScreen({super.key});

  @override
  State<TidyBucketsScreen> createState() => _TidyBucketsScreenState();
}

class _TidyBucketsScreenState extends State<TidyBucketsScreen> {
  final Map<String, String> _original = {};

  @override
  void initState() {
    super.initState();
    final provider = context.read<ThoughtProvider>();
    for (final b in provider.buckets) {
      final name = (b['name'] ?? '').toString();
      if (name.trim().isEmpty) continue;
      _original[name] = BucketKinds.normalize((b['kind'] ?? '').toString());
    }
  }

  Future<void> _undo(AppColors colors) async {
    final provider = context.read<ThoughtProvider>();
    for (final e in _original.entries) {
      await provider.setBucketKind(e.key, e.value);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Undid bucket changes.', style: appFont(color: colors.text))));
  }

  Future<void> _setAllEveryday() async {
    final provider = context.read<ThoughtProvider>();
    for (final b in provider.buckets) {
      final name = (b['name'] ?? '').toString();
      if (name.trim().isEmpty) continue;
      await provider.setBucketKind(name, LibraryKinds.everyday);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ThoughtProvider>();
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    final buckets = provider.buckets.where((b) {
      final type = ((b['type'] ?? '') as String).toLowerCase();
      return type != 'raw' && type != 'main' && type != 'sides';
    }).toList();
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        title: Text('Tidy buckets', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () => _undo(colors), child: Text('Undo', style: appFont(color: colors.gold, fontWeight: FontWeight.w700))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Give each bucket a kind. This only changes labels; no ideas are deleted.',
              style: appFont(color: colors.mute, fontSize: 13, height: 1.4)),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _setAllEveryday,
            child: Text('Set the rest to Everyday', style: appFont(color: colors.text, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          for (final b in buckets) ...[
            _bucketRow(context, colors, (b['name'] ?? '').toString(), BucketKinds.normalize((b['kind'] ?? '').toString())),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _bucketRow(BuildContext context, AppColors colors, String name, String kind) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: appFont(color: colors.text, fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in LibraryKinds.all)
            ChoiceChip(
              label: Text(LibraryKinds.singular(k)),
              selected: kind == k,
              onSelected: (_) async {
                await context.read<ThoughtProvider>().setBucketKind(name, k);
              },
            ),
        ]),
      ]),
    );
  }
}
