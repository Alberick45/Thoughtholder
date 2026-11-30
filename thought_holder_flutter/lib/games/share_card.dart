import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';

/// What goes on a picture people can share.
class ShareCardData {
  final String kicker; // small line above the big one, e.g. the game name
  final String big; // the headline number or word
  final String? sub; // under the big text
  final int level;
  final String levelTitle;
  final double levelProgress; // 0..1
  final List<String> lines; // a few extra facts
  const ShareCardData({
    required this.kicker,
    required this.big,
    this.sub,
    required this.level,
    required this.levelTitle,
    required this.levelProgress,
    this.lines = const [],
  });
}

const _gold = Color(0xFFFFC61A);

/// Draws a 1080 x 1080 card straight onto a canvas (no widgets needed).
Future<Uint8List> renderShareCard(ShareCardData d) async {
  const size = 1080.0;
  final recorder = ui.PictureRecorder();
  final c = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Background and glow
  c.drawRect(
    const Rect.fromLTWH(0, 0, size, size),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(size, size),
          const [Color(0xFF121214), Color(0xFF2B2209)]),
  );
  c.drawCircle(
    const Offset(880, 220),
    380,
    Paint()
      ..shader = ui.Gradient.radial(const Offset(880, 220), 380,
          [_gold.withValues(alpha: .35), _gold.withValues(alpha: 0)]),
  );
  c.drawCircle(const Offset(120, 980), 260,
      Paint()..shader = ui.Gradient.radial(const Offset(120, 980), 260, [
        const Color(0xFF7E57C2).withValues(alpha: .35),
        const Color(0xFF7E57C2).withValues(alpha: 0)
      ]));

  void text(String s, double x, double y, double fs,
      {Color color = const Color(0xFFEDEAE0),
      FontWeight w = FontWeight.w700,
      double maxW = 960,
      TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: color, fontSize: fs, fontWeight: w, height: 1.15)),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: maxW);
    final dx = align == TextAlign.center ? x + (maxW - tp.width) / 2 : x;
    tp.paint(c, Offset(dx, y));
  }

  // Header
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(60, 60, 84, 84), const Radius.circular(22)),
      Paint()..color = _gold);
  text('TH', 60, 82, 44, color: const Color(0xFF121214), w: FontWeight.w900, maxW: 84, align: TextAlign.center);
  text('ThoughtHolder', 166, 66, 48, color: _gold, w: FontWeight.w900);
  text('Brain games for busy minds', 166, 120, 28, color: const Color(0xFFA9A595), w: FontWeight.w500);

  // The big moment
  text(d.kicker, 60, 250, 44, color: const Color(0xFFEDEAE0), w: FontWeight.w700);
  text(d.big, 60, 310, d.big.length > 5 ? 150 : 230, color: _white, w: FontWeight.w900);
  if (d.sub != null) {
    text(d.sub!, 60, d.big.length > 5 ? 480 : 590, 42, color: _gold, w: FontWeight.w700);
  }

  // Level badge and bar
  const badgeY = 700.0;
  c.drawCircle(const Offset(130, badgeY + 50), 56, Paint()..color = _gold);
  text('${d.level}', 74, badgeY + 10, 70,
      color: const Color(0xFF121214), w: FontWeight.w900, maxW: 112, align: TextAlign.center);
  text('Level ${d.level} · ${d.levelTitle}', 210, badgeY, 44, w: FontWeight.w800, maxW: 800);
  final bar = RRect.fromRectAndRadius(const Rect.fromLTWH(210, badgeY + 64, 780, 22), const Radius.circular(11));
  c.drawRRect(bar, Paint()..color = const Color(0xFF34343A));
  final w = (780 * d.levelProgress.clamp(0.03, 1.0)).toDouble();
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(210, badgeY + 64, w, 22), const Radius.circular(11)),
      Paint()..color = _gold);

  // A few facts
  var y = 830.0;
  for (final l in d.lines.take(2)) {
    text(l, 60, y, 32, color: const Color(0xFFA9A595), w: FontWeight.w500);
    y += 44;
  }

  // Footer call to action
  c.drawRect(const Rect.fromLTWH(0, 940, size, 140), Paint()..color = _gold);
  text('Think you can beat me?', 60, 962, 46, color: const Color(0xFF121214), w: FontWeight.w900);
  text('Get the app: github.com/Alberick45/Thoughtholder', 60, 1022, 30,
      color: const Color(0xFF3A2E00), w: FontWeight.w700);

  final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

const _white = Color(0xFFFFFFFF);
