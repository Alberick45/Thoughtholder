import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../utils/pointer_style.dart';
import 'game_widgets.dart';
import 'progress_widgets.dart';

/// Large, forgiving on-screen button used by the arcade games.
class ArcadeButton extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final double height;
  const ArcadeButton({
    super.key,
    required this.colors,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.height = 64,
  });

  @override
  Widget build(BuildContext context) {
    final fg = primary ? colors.bg : colors.text;
    final bg = primary ? colors.gold : colors.card;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          mouseCursor: PointerStyle.hover,
          onTap: onPressed,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primary ? colors.gold : colors.line),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 28),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(
                        color: fg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small label + value block for score, level and so on.
class ArcadeStat extends StatelessWidget {
  final AppColors colors;
  final String label;
  final String value;
  const ArcadeStat(
      {super.key,
      required this.colors,
      required this.label,
      required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: appFont(
                color: colors.mute,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                height: 1.1)),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: appFont(
                color: colors.text,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.1)),
      ],
    );
  }
}

/// Card shown over the playfield for pause and game over.
class ArcadeOverlayCard extends StatelessWidget {
  final AppColors colors;
  final String title;
  final List<String> lines;
  final bool highlight; // for "New best!"
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? shareText; // when set, shows a Share result button
  const ArcadeOverlayCard({
    super.key,
    required this.colors,
    required this.title,
    required this.lines,
    required this.primaryLabel,
    required this.onPrimary,
    this.highlight = false,
    this.secondaryLabel,
    this.onSecondary,
    this.shareText,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: GameCard(
          colors: colors,
          accent: colors.gold,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: appFont(
                      color: colors.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final l in lines)
                Text(l,
                    textAlign: TextAlign.center,
                    style: appFont(
                        color: l == 'New best!' ? colors.gold : colors.mute,
                        fontSize: l == 'New best!' ? 18 : 15,
                        fontWeight: l == 'New best!'
                            ? FontWeight.w800
                            : FontWeight.w500)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ArcadeButton(
                  colors: colors,
                  icon: Icons.play_arrow_rounded,
                  label: primaryLabel,
                  primary: true,
                  onPressed: onPrimary,
                ),
              ),
              if (shareText != null)
                TextButton.icon(
                  onPressed: () => shareWords(context, shareText!),
                  icon: Icon(Icons.ios_share_rounded, size: 18, color: colors.gold),
                  label: Text('Share result', style: appFont(color: colors.gold, fontSize: 14)),
                ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 8),
                TextButton(
                    onPressed: onSecondary,
                    child: Text(secondaryLabel!,
                        style: appFont(color: colors.mute, fontSize: 14))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
