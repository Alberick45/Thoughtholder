import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../widgets/bucket_chooser.dart';

/// Wraps an idea card while "Select several" is on: a tap ticks it instead of opening it.
class BulkSelectable extends StatelessWidget {
  final bool selected;
  final VoidCallback onToggle;
  final AppColors colors;
  final Widget child;
  const BulkSelectable({
    super.key,
    required this.selected,
    required this.onToggle,
    required this.colors,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: selected,
      label: selected ? 'Selected' : 'Not selected',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        child: Stack(children: [
          AbsorbPointer(child: child),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: selected ? colors.gold : Colors.transparent, width: 2.5),
                  color: selected ? colors.gold.withValues(alpha: 0.08) : Colors.transparent,
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: IgnorePointer(
              child: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected ? colors.gold : colors.mute,
                size: 26,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Count and actions for the ideas chosen. Buttons stay in place and switch off
/// (never vanish) when nothing is chosen.
class BulkActionBar extends StatelessWidget {
  final AppColors colors;
  final int count;
  final bool allSelected;
  final VoidCallback onSelectAll;
  final VoidCallback onMove;
  final VoidCallback onTrash;
  final VoidCallback onCancel;
  const BulkActionBar({
    super.key,
    required this.colors,
    required this.count,
    required this.allSelected,
    required this.onSelectAll,
    required this.onMove,
    required this.onTrash,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final has = count > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.gold.withValues(alpha: 0.6)),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 2,
        children: [
          Text(
            has ? '$count selected' : 'Tap ideas to choose them',
            style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 6),
          TextButton(onPressed: onSelectAll, child: Text(allSelected ? 'Clear' : 'Select all shown')),
          TextButton.icon(
            onPressed: has ? onMove : null,
            icon: const Icon(Icons.drive_file_move_outline, size: 18),
            label: const Text('Move'),
          ),
          TextButton.icon(
            onPressed: has ? onTrash : null,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Trash'),
          ),
          TextButton(onPressed: onCancel, child: const Text('Done')),
        ],
      ),
    );
  }
}

/// Asks which bucket the chosen ideas go to. Returns the name, or null if dismissed.
Future<String?> pickBucketForMany(
  BuildContext context, {
  required AppColors colors,
  required List<String> buckets,
  required int count,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Move $count ${count == 1 ? 'idea' : 'ideas'} to...',
                style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            BucketChooser(
              colors: colors,
              suggestions: const [],
              buckets: buckets,
              onPick: (b) => Navigator.pop(ctx, b),
              onCreateNew: () async {
                final name = await _askNewBucketName(ctx, colors);
                if (name != null && ctx.mounted) Navigator.pop(ctx, name);
              },
            ),
          ]),
        ),
      ),
    ),
  );
}

Future<String?> _askNewBucketName(BuildContext context, AppColors colors) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.card,
      title: Text('New bucket', style: appFont(color: colors.text, fontWeight: FontWeight.w800)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        style: TextStyle(color: colors.text),
        decoration: InputDecoration(hintText: 'Name', hintStyle: TextStyle(color: colors.mute)),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isEmpty ? null : ctrl.text.trim()),
          child: const Text('Create'),
        ),
      ],
    ),
  );
}
