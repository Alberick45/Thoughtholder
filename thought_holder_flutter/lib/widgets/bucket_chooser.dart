import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../games/game_widgets.dart';
import '../services/bucket_suggester.dart';

/// Picks a bucket with as little thinking as possible:
/// 1-3 best matches up front (one tap), everything else tucked behind
/// "All buckets", and a one-tap "New bucket".
class BucketChooser extends StatefulWidget {
  final AppColors colors;
  final List<BucketSuggestion> suggestions;
  final List<String> buckets;
  final ValueChanged<String> onPick;
  final VoidCallback onCreateNew;
  const BucketChooser({
    super.key,
    required this.colors,
    required this.suggestions,
    required this.buckets,
    required this.onPick,
    required this.onCreateNew,
  });

  @override
  State<BucketChooser> createState() => _BucketChooserState();
}

class _BucketChooserState extends State<BucketChooser> {
  late bool _showAll = widget.suggestions.isEmpty;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final q = _query.trim().toLowerCase();
    final shown = widget.buckets.where((b) => q.isEmpty || b.toLowerCase().contains(q)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.suggestions.isNotEmpty) ...[
        SectionTitle('Best matches', colors: colors),
        for (final s in widget.suggestions) _suggestionTile(colors, s),
      ],
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: TextButton.icon(
            onPressed: () => setState(() => _showAll = !_showAll),
            icon: Icon(_showAll ? Icons.expand_less : Icons.expand_more, color: colors.mute),
            label: Text(
              _showAll ? 'Hide other buckets' : 'Other buckets (${widget.buckets.length})',
              style: appFont(color: colors.mute, fontSize: 14, fontWeight: FontWeight.w700),
            ),
            style: TextButton.styleFrom(alignment: Alignment.centerLeft),
          ),
        ),
        OutlinedButton.icon(
          onPressed: widget.onCreateNew,
          icon: Icon(Icons.add, size: 18, color: colors.gold),
          label: Text('New', style: appFont(color: colors.gold, fontSize: 13, fontWeight: FontWeight.w800, height: 1.1)),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: colors.gold.withValues(alpha: .5)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ]),
      if (_showAll) ...[
        const SizedBox(height: 4),
        TextField(
          style: appFont(color: colors.text, fontSize: 15),
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.search, color: colors.mute),
            hintText: 'Search buckets',
            hintStyle: appFont(color: colors.mute, fontSize: 15),
            isDense: true,
            filled: true,
            fillColor: colors.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: colors.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: colors.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: colors.gold)),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('No buckets match. Tap New to create one.', style: appFont(color: colors.mute, fontSize: 13)),
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: [for (final b in shown) _chip(colors, b)]),
      ],
    ]);
  }

  Widget _suggestionTile(AppColors colors, BucketSuggestion s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GameCard(
        colors: colors,
        accent: s.isNew ? null : colors.gold,
        onTap: () => widget.onPick(s.name),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          Icon(s.isNew ? Icons.create_new_folder_outlined : Icons.folder_outlined, color: colors.gold, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.isNew ? 'Create "${s.name}"' : s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800, height: 1.2)),
              Text(s.reason, style: appFont(color: colors.mute, fontSize: 12, height: 1.3)),
            ]),
          ),
          Icon(Icons.chevron_right, color: colors.mute),
        ]),
      ),
    );
  }

  Widget _chip(AppColors colors, String b) {
    return Material(
      color: colors.card,
      shape: StadiumBorder(side: BorderSide(color: colors.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => widget.onPick(b),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.folder_outlined, size: 16, color: colors.gold),
            const SizedBox(width: 8),
            Flexible(
              child: Text(b,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.2)),
            ),
          ]),
        ),
      ),
    );
  }
}
