import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app_theme.dart';
import '../settings_service.dart';
import '../utils/pointer_style.dart';
import '../utils/sub_steps.dart' show formatClock;
import 'game_widgets.dart';
import 'player_progress.dart';
import 'share_card.dart';
import '../services/gamification_service.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Where the player stands right now. This is the one shared level from the
/// profile, so playing a game never starts a second, separate level.
class Standing {
  final int level;
  final String title;
  final int xp;
  final double progress;
  final int toNext;
  const Standing(this.level, this.title, this.xp, this.progress, this.toNext);
}

Standing standing() {
  final g = GamificationService.instance;
  return Standing(g.level, g.selectedTitle, g.totalXp, g.levelProgress,
      (g.nextLevelTargetXp - g.currentLevelXp).clamp(0, 1 << 30));
}

/// Opens the share sheet, or copies the words if sharing is not available.
Future<void> shareWords(BuildContext context, String text, {ShareCardData? card}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    if (card != null) {
      try {
        final png = await renderShareCard(card);
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}${Platform.pathSeparator}thoughtholder_share.png');
        await file.writeAsBytes(png, flush: true);
        await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')], text: text);
        return;
      } catch (_) {
        // No picture available here: share the words alone.
      }
    }
    await Share.share(text);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(const SnackBar(content: Text('Copied. Paste it into any chat.')));
  }
}

/// A running mm:ss clock that follows a [Stopwatch] owned by the screen.
class GameClock extends StatefulWidget {
  final Stopwatch watch;
  final AppColors colors;
  const GameClock({super.key, required this.watch, required this.colors});
  @override
  State<GameClock> createState() => _GameClockState();
}

class _GameClockState extends State<GameClock> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.watch.isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.timer_outlined, size: 16, color: widget.colors.mute),
        const SizedBox(width: 4),
        Text(formatClock(widget.watch.elapsed),
            style: appFont(color: widget.colors.mute, fontSize: 14, fontWeight: FontWeight.w700)),
      ]);
}

/// Under every result: XP earned, level, and ways to share.
class GameResultFooter extends StatelessWidget {
  final AppColors colors;
  final String gameId;
  final int score;
  const GameResultFooter({super.key, required this.colors, required this.gameId, required this.score});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final award = settings.lastAward;
    final st = standing();
    final level = st.level;
    return Column(children: [
      if (award.xp > 0)
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.goldBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.gold.withValues(alpha: .5)),
          ),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(award.leveledUp ? Icons.workspace_premium : Icons.bolt, color: colors.gold),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  award.leveledUp
                      ? 'Level up! You are Level $level, ${st.title}'
                      : '+${award.xp} XP · Level $level',
                  style: appFont(color: colors.text, fontWeight: FontWeight.w800),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: st.progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: colors.gold,
              backgroundColor: colors.line,
            ),
            const SizedBox(height: 4),
            Text('${st.toNext} XP to Level ${level + 1}',
                style: appFont(color: colors.mute, fontSize: 12)),
          ]),
        ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => shareWords(context, shareResultText(gameId, score, st.level, st.title),
                card: resultCard(settings, gameId, score)),
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Share result'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScoreboardScreen())),
            icon: const Icon(Icons.emoji_events_outlined, size: 18),
            label: const Text('My scores'),
          ),
        ),
      ]),
    ]);
  }
}

/// A slim level bar for the top of the Games menu.
class LevelStrip extends StatelessWidget {
  final AppColors colors;
  const LevelStrip({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsService>(); // repaint when a game finishes
    final st = standing();
    final level = st.level;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          mouseCursor: PointerStyle.hover,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScoreboardScreen())),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.line),
            ),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: colors.goldBg, shape: BoxShape.circle),
                child: Text('$level', style: appFont(color: colors.gold, fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Level $level · ${st.title}',
                      style: appFont(color: colors.text, fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: st.progress,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(3),
                    color: colors.gold,
                    backgroundColor: colors.line,
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Icon(Icons.chevron_right, color: colors.mute),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Levels, XP and every best score, with ways to share them.
class ScoreboardScreen extends StatelessWidget {
  const ScoreboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    final st = standing();
    final xp = st.xp;
    final level = st.level;
    final bests = settings.allGameBests();
    final played = gameInfo.entries.where((e) => (bests[e.key] ?? 0) > 0).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('My scores')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GameCard(
                colors: colors,
                accent: colors.gold,
                child: Column(children: [
                  Text('Level $level', style: appFont(color: colors.text, fontSize: 32, fontWeight: FontWeight.w800)),
                  Text(st.title, style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: st.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: colors.gold,
                    backgroundColor: colors.line,
                  ),
                  const SizedBox(height: 6),
                  Text('$xp XP · ${st.toNext} to Level ${level + 1}',
                      style: appFont(color: colors.mute, fontSize: 13)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => shareWords(context, scorecardText(st.level, st.title, xp, bests), card: scorecardCard(settings)),
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text('Share scorecard'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => shareWords(context, shareLevelText(st.level, st.title), card: levelCard(settings)),
                    icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                    label: const Text('Share my level'),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text('Works offline: send the text, and your friend can compare by reading it.',
                  style: appFont(color: colors.mute, fontSize: 12)),
              SectionTitle('Best scores', colors: colors),
              if (played.isEmpty)
                Text('Play a game and your best scores show up here.', style: appFont(color: colors.mute))
              else
                for (final e in played)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: colors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.line),
                      ),
                      child: Row(children: [
                        Expanded(child: Text(e.value.name, style: appFont(color: colors.text, fontWeight: FontWeight.w600))),
                        Text('${bests[e.key]} ${e.value.unit}', style: appFont(color: colors.gold, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => shareWords(
                    context,
                    'Try ThoughtHolder: catch ideas, finish tasks, and train your brain with games.\n'
                    'Get the app: $appDownloadUrl'),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Invite a friend'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
/// Picture for one game result.
ShareCardData resultCard(SettingsService s, String gameId, int score) {
  final info = gameInfo[gameId];
  final st = standing();
  final xp = st.xp, level = st.level;
  return ShareCardData(
    kicker: gameName(gameId),
    big: '$score',
    sub: info?.unit,
    level: level,
    levelTitle: st.title,
    levelProgress: st.progress,
    lines: ['$xp XP in total'],
  );
}

/// Picture for the player's level.
ShareCardData levelCard(SettingsService s) {
  final st = standing();
  final xp = st.xp, level = st.level;
  final played = s.allGameBests().values.where((b) => b > 0).length;
  return ShareCardData(
    kicker: 'I levelled up!',
    big: 'Level $level',
    sub: st.title,
    level: level,
    levelTitle: st.title,
    levelProgress: st.progress,
    lines: ['$xp XP', '$played games played'],
  );
}

/// Picture for the full scorecard: the top scores, written large.
ShareCardData scorecardCard(SettingsService s) {
  final st = standing();
  final level = st.level;
  final bests = s.allGameBests();
  final top = gameInfo.entries.where((e) => (bests[e.key] ?? 0) > 0).toList()
    ..sort((a, b) => bests[b.key]!.compareTo(bests[a.key]!));
  return ShareCardData(
    kicker: 'My ThoughtHolder scores',
    big: 'Level $level',
    sub: top.isEmpty ? 'Just getting started' : '${top.length} games played',
    level: level,
    levelTitle: st.title,
    levelProgress: st.progress,
    lines: [for (final e in top.take(2)) '${e.value.name}: ${bests[e.key]} ${e.value.unit}'],
  );
}
