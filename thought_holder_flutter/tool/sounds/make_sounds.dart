// Generates assets/sounds/{soft,crisp}/*.wav (44.1 kHz, mono, 16-bit PCM).
// Run from the project root:  dart run tool/sounds/make_sounds.dart
//
// soft  = warm marimba/kalimba-like plucks, slow-ish attacks, low-passed.
// crisp = bright glass/bell partials, short clicks, precise.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int sr = 44100;
const double twoPi = 2 * math.pi;

bool crisp = false; // current pack

// ---------------------------------------------------------------- helpers
double mtof(num m) => 440.0 * math.pow(2.0, (m - 69) / 12.0);

int _seed = 12345;
double rnd() {
  // deterministic LCG noise in [-1, 1]
  _seed = (_seed * 1664525 + 1013904223) & 0xFFFFFFFF;
  return (_seed / 0x7FFFFFFF) - 1.0;
}

class Buf {
  final Float64List d;
  Buf(double seconds) : d = Float64List((seconds * sr).round());
  int get n => d.length;
}

/// Pitched strike. Soft = marimba/kalimba, crisp = glass bell (inharmonic).
/// Every partial has its own exponential decay.
void note(Buf b, double t, double midi, double amp, double dur) {
  final f = mtof(midi);
  // [ratio, amp, decayFactor]
  final List<List<double>> parts = crisp
      ? [
          [1.0, 1.0, 1.0],
          [2.76, 0.45, 0.6],
          [5.40, 0.28, 0.35],
          [8.93, 0.14, 0.2],
        ]
      : [
          [1.0, 1.0, 1.0],
          [3.93, 0.22, 0.28],
          [9.2, 0.05, 0.1],
        ];
  final attack = crisp ? 0.002 : 0.006;
  final start = (t * sr).round();
  if (start >= b.n) return;
  final len = math.min(b.n - start, ((dur * 1.6) * sr).round());
  for (final p in parts) {
    final pf = f * p[0];
    if (pf > 15000) continue;
    final tau = dur * p[2] / 6.9; // -60 dB at dur*factor
    for (int i = 0; i < len; i++) {
      final tt = i / sr;
      final env = math.exp(-tt / tau) * (tt < attack ? tt / attack : 1.0);
      b.d[start + i] += amp * p[1] * env * math.sin(twoPi * pf * tt);
    }
  }
}

/// Warm tone (sine + soft harmonics) with optional glide and tremolo.
void tone(Buf b, double t, double f0, double f1, double amp, double dur,
    {double attack = 0.008, double h2 = 0.25, double h3 = 0.06, double trem = 0}) {
  final start = (t * sr).round();
  final len = math.min(b.n - start, (dur * sr).round());
  double ph = 0;
  for (int i = 0; i < len; i++) {
    final p = i / len;
    final f = f0 + (f1 - f0) * p;
    ph += twoPi * f / sr;
    final tt = i / sr;
    final env = math.exp(-3.2 * p) *
        (tt < attack ? tt / attack : 1.0) *
        (p > 0.85 ? (1 - p) / 0.15 : 1.0);
    final am = trem > 0 ? (0.65 + 0.35 * math.sin(twoPi * trem * tt)) : 1.0;
    b.d[start + i] +=
        amp * env * am * (math.sin(ph) + h2 * math.sin(2 * ph) + h3 * math.sin(3 * ph));
  }
}

/// Biquad band-pass noise burst with exponential decay (clicks, taps, thocks).
void click(Buf b, double t, double dur, double fc, double q, double amp,
    {double attack = 0.0008}) {
  final start = (t * sr).round();
  if (start >= b.n) return;
  final len = math.min(b.n - start, (dur * 3 * sr).round());
  final w = twoPi * fc / sr;
  final alpha = math.sin(w) / (2 * q);
  final b0 = alpha, b2 = -alpha, a0 = 1 + alpha;
  final a1 = -2 * math.cos(w), a2 = 1 - alpha;
  double x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  final tau = dur / 4.6;
  for (int i = 0; i < len; i++) {
    final x = rnd();
    final y = (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    final tt = i / sr;
    final env = math.exp(-tt / tau) * (tt < attack ? tt / attack : 1.0);
    b.d[start + i] += amp * env * y * 2.5;
  }
}

/// Filtered-noise sweep (swipes / whooshes): state-variable band-pass whose
/// centre glides f0 -> f1 under a smooth raised-sine envelope.
void sweep(Buf b, double t, double dur, double f0, double f1, double q, double amp,
    {double peakAt = 0.45}) {
  final start = (t * sr).round();
  final len = math.min(b.n - start, (dur * sr).round());
  double low = 0, band = 0;
  for (int i = 0; i < len; i++) {
    final p = i / len;
    final fc = f0 * math.pow(f1 / f0, p);
    final f = 2 * math.sin(math.pi * fc / sr);
    final x = rnd();
    low += f * band;
    final high = x - low - band / q;
    band += f * high;
    final pe = p < peakAt ? 0.5 * p / peakAt : 0.5 + 0.5 * (p - peakAt) / (1 - peakAt);
    final env = math.pow(math.sin(math.pi * pe), 2).toDouble();
    b.d[start + i] += amp * env * band * 0.9;
  }
}

/// Low thud: pitch-dropping sine plus a little low-passed noise.
void thud(Buf b, double t, double dur, double f0, double f1, double amp) {
  final start = (t * sr).round();
  final len = math.min(b.n - start, (dur * sr).round());
  double ph = 0, lp = 0;
  for (int i = 0; i < len; i++) {
    final tt = i / sr;
    final f = f1 + (f0 - f1) * math.exp(-tt * 18);
    ph += twoPi * f / sr;
    final env = math.exp(-tt * 6.9 / dur) * (tt < 0.004 ? tt / 0.004 : 1.0);
    lp += 0.08 * (rnd() - lp);
    b.d[start + i] += amp * env * (math.sin(ph) + 1.6 * lp * math.exp(-tt * 40));
  }
}

// ------------------------------------------------------ finishing chain
void lowpass(Float64List d, double fc, {int passes = 2}) {
  final a = 1 - math.exp(-twoPi * fc / sr);
  for (int k = 0; k < passes; k++) {
    double y = 0;
    for (int i = 0; i < d.length; i++) {
      y += a * (d[i] - y);
      d[i] = y;
    }
  }
}

void highpass(Float64List d, double fc) {
  final a = math.exp(-twoPi * fc / sr);
  double px = 0, py = 0;
  for (int i = 0; i < d.length; i++) {
    final x = d[i];
    final y = a * (py + x - px);
    px = x;
    py = y;
    d[i] = y;
  }
}

/// Subtle short room tail: a few damped echoes.
void reverb(Float64List d, double wet, List<double> tapsMs) {
  final src = Float64List.fromList(d);
  final gains = [0.55, 0.38, 0.27, 0.18];
  for (int k = 0; k < tapsMs.length; k++) {
    final off = (tapsMs[k] * sr / 1000).round();
    double y = 0;
    for (int i = 0; i + off < d.length; i++) {
      y += 0.45 * (src[i] - y);
      d[i + off] += wet * gains[k % gains.length] * y;
    }
  }
}

Float64List finish(Buf b,
    {double wet = 0.0, List<double> taps = const [23, 41, 67], double peak = 0.7}) {
  final d = b.d;
  highpass(d, 30);
  if (wet > 0) reverb(d, wet, taps);
  if (!crisp) {
    lowpass(d, 3800, passes: 2);
  } else {
    lowpass(d, 12000, passes: 1);
  }
  highpass(d, 30);
  double mean = 0;
  for (final v in d) {
    mean += v;
  }
  mean /= d.length;
  for (int i = 0; i < d.length; i++) {
    d[i] -= mean;
  }
  // fades: 1.5 ms in, cosine tail out over last 12 ms (or a third of the file)
  final fin = (0.0015 * sr).round();
  final fout = math.min(d.length ~/ 3, (0.012 * sr).round());
  for (int i = 0; i < fin && i < d.length; i++) {
    d[i] *= 0.5 - 0.5 * math.cos(math.pi * i / fin);
  }
  for (int i = 0; i < fout; i++) {
    d[d.length - 1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fout);
  }
  double mx = 0;
  for (final v in d) {
    mx = math.max(mx, v.abs());
  }
  final g = mx > 0 ? peak / mx : 1.0;
  for (int i = 0; i < d.length; i++) {
    d[i] *= g;
  }
  return d;
}

Uint8List wav(Float64List d) {
  final data = ByteData(44 + d.length * 2);
  void s(int o, String t) {
    for (int i = 0; i < 4; i++) {
      data.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  data.setUint32(4, 36 + d.length * 2, Endian.little);
  s(8, 'WAVE');
  s(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sr, Endian.little);
  data.setUint32(28, sr * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  s(36, 'data');
  data.setUint32(40, d.length * 2, Endian.little);
  for (int i = 0; i < d.length; i++) {
    data.setInt16(44 + i * 2, (d[i] * 32767).round().clamp(-32767, 32767), Endian.little);
  }
  return data.buffer.asUint8List();
}

// -------------------------------------------------------------- sounds
double get _tapF => crisp ? 3600 : 1300;

final Map<String, Float64List Function()> sounds = {
  'tap': () {
    final b = Buf(0.08);
    click(b, 0, 0.018, _tapF, 2.2, 0.8);
    note(b, 0, crisp ? 84 : 72, 0.5, 0.05);
    return finish(b, wet: 0.05, taps: [9, 17]);
  },
  'tab_switch': () {
    final b = Buf(0.10);
    click(b, 0, 0.012, _tapF, 2.2, 0.5);
    note(b, 0, crisp ? 79 : 67, 0.45, 0.05);
    note(b, 0.035, crisp ? 84 : 72, 0.55, 0.06);
    return finish(b, wet: 0.05, taps: [9, 17]);
  },
  'popup_open': () {
    final b = Buf(0.15);
    sweep(b, 0, 0.1, 500, 2400, 1.6, 0.35);
    note(b, 0.0, crisp ? 76 : 69, 0.5, 0.09);
    note(b, 0.05, crisp ? 83 : 76, 0.6, 0.1);
    return finish(b, wet: 0.08, taps: [13, 27]);
  },
  'popup_close': () {
    final b = Buf(0.15);
    sweep(b, 0, 0.1, 2200, 450, 1.6, 0.3, peakAt: 0.3);
    note(b, 0.0, crisp ? 83 : 76, 0.5, 0.08);
    note(b, 0.05, crisp ? 76 : 69, 0.55, 0.1);
    return finish(b, wet: 0.08, taps: [13, 27]);
  },
  'switch_on': () {
    final b = Buf(0.15);
    click(b, 0, 0.01, _tapF, 2.5, 0.4);
    note(b, 0.0, crisp ? 79 : 72, 0.55, 0.08);
    note(b, 0.06, crisp ? 86 : 79, 0.65, 0.1);
    return finish(b, wet: 0.07, taps: [11, 23]);
  },
  'switch_off': () {
    final b = Buf(0.15);
    click(b, 0, 0.01, _tapF * 0.7, 2.5, 0.4);
    note(b, 0.0, crisp ? 86 : 79, 0.5, 0.07);
    note(b, 0.06, crisp ? 79 : 72, 0.55, 0.1);
    return finish(b, wet: 0.07, taps: [11, 23]);
  },
  'menu_open': () {
    final b = Buf(0.12);
    sweep(b, 0, 0.08, 700, 2800, 1.8, 0.3);
    note(b, 0.02, crisp ? 81 : 74, 0.6, 0.09);
    return finish(b, wet: 0.07, taps: [11, 23]);
  },
  'swipe': () {
    final b = Buf(0.15);
    if (crisp) {
      sweep(b, 0, 0.14, 700, 4500, 1.3, 0.9);
    } else {
      sweep(b, 0, 0.14, 350, 1700, 1.1, 0.9);
    }
    return finish(b, wet: 0.04, taps: [9, 19]);
  },
  'threshold_click': () {
    final b = Buf(0.05);
    click(b, 0, 0.012, crisp ? 3000 : 1500, 3, 0.8);
    note(b, 0, crisp ? 88 : 79, 0.4, 0.03);
    return finish(b);
  },
  'save': () {
    final b = Buf(0.40);
    note(b, 0.00, crisp ? 79 : 72, 0.7, 0.22);
    note(b, 0.09, crisp ? 83 : 76, 0.7, 0.22);
    note(b, 0.18, crisp ? 86 : 79, 0.8, 0.28);
    return finish(b, wet: 0.14);
  },
  'drop': () {
    final b = Buf(0.20);
    thud(b, 0, 0.14, 260, 110, 0.7);
    note(b, 0.03, crisp ? 79 : 72, 0.35, 0.12);
    return finish(b, wet: 0.08, taps: [15, 29]);
  },
  'done': () {
    final b = Buf(0.35);
    note(b, 0.00, crisp ? 81 : 74, 0.7, 0.2);
    note(b, 0.10, crisp ? 88 : 81, 0.85, 0.25);
    return finish(b, wet: 0.14);
  },
  'celebrate': () {
    final b = Buf(0.95);
    final off = crisp ? 0 : -12; // soft pack sits an octave lower
    final arp = [84, 88, 91, 96, 100];
    for (int i = 0; i < arp.length; i++) {
      note(b, i * 0.08, (arp[i] + off).toDouble(), 0.65, 0.3);
    }
    // final chord
    for (final m in [84, 88, 91]) {
      note(b, 0.40, (m + (crisp ? 0 : -12)).toDouble(), 0.5, 0.5);
    }
    // sparkle
    final sp = [96, 100, 103, 108, 100, 105];
    for (int i = 0; i < sp.length; i++) {
      note(b, 0.45 + i * 0.06, (sp[i] + (crisp ? 0 : -12)).toDouble(), 0.22, 0.15);
    }
    return finish(b, wet: 0.16, taps: [29, 53, 79]);
  },
  'trash': () {
    final b = Buf(0.25);
    sweep(b, 0, 0.22, 2200, 260, 1.2, 0.9, peakAt: 0.25);
    thud(b, 0.12, 0.1, 150, 80, 0.25);
    return finish(b, wet: 0.06, taps: [13, 27]);
  },
  'delete_forever': () {
    final b = Buf(0.35);
    sweep(b, 0, 0.3, 2800, 150, 1.0, 0.9, peakAt: 0.2);
    thud(b, 0.17, 0.16, 130, 55, 0.5);
    note(b, 0.17, 48, 0.2, 0.15);
    return finish(b, wet: 0.1, taps: [17, 37]);
  },
  'undo': () {
    final b = Buf(0.25);
    note(b, 0.00, crisp ? 83 : 76, 0.6, 0.15);
    note(b, 0.09, crisp ? 76 : 69, 0.7, 0.18);
    sweep(b, 0.0, 0.14, 1800, 700, 1.5, 0.12);
    return finish(b, wet: 0.1);
  },
  'error': () {
    // soft "uh-oh": falling minor third, mellow tones, no harsh edges
    final b = Buf(0.35);
    tone(b, 0.00, mtof(crisp ? 62 : 60), mtof(crisp ? 61 : 59), 0.7, 0.14, h2: 0.3, h3: 0.08);
    tone(b, 0.15, mtof(crisp ? 57 : 55), mtof(crisp ? 55.5 : 53.5), 0.8, 0.2, h2: 0.3, h3: 0.08);
    return finish(b, wet: 0.08, taps: [19, 37]);
  },
  'key': () {
    final b = Buf(0.05);
    click(b, 0, 0.012, crisp ? 2600 : 1000, 2.0, 0.9);
    thud(b, 0, 0.03, crisp ? 320 : 220, crisp ? 200 : 140, 0.3);
    return finish(b);
  },
  'key_space': () {
    final b = Buf(0.08);
    click(b, 0, 0.018, crisp ? 1500 : 700, 1.6, 0.8);
    thud(b, 0, 0.05, crisp ? 220 : 160, crisp ? 130 : 95, 0.5);
    return finish(b);
  },
  'key_enter': () {
    final b = Buf(0.11);
    click(b, 0, 0.012, crisp ? 2400 : 950, 2.0, 0.8);
    thud(b, 0.0, 0.04, crisp ? 280 : 200, crisp ? 170 : 120, 0.35);
    click(b, 0.032, 0.02, crisp ? 1300 : 600, 1.6, 0.7);
    thud(b, 0.032, 0.06, crisp ? 190 : 140, crisp ? 110 : 85, 0.5);
    return finish(b);
  },
  'record_start': () {
    final b = Buf(0.18);
    note(b, 0.00, crisp ? 79 : 72, 0.6, 0.1);
    note(b, 0.07, crisp ? 86 : 79, 0.8, 0.14);
    return finish(b, wet: 0.08, taps: [13, 27]);
  },
  'record_saved': () {
    final b = Buf(0.30);
    note(b, 0.00, crisp ? 86 : 79, 0.65, 0.15);
    note(b, 0.09, crisp ? 83 : 76, 0.6, 0.15);
    note(b, 0.18, crisp ? 91 : 84, 0.8, 0.2);
    return finish(b, wet: 0.12);
  },

  // ----- games -----
  'game_flip': () {
    final b = Buf(0.09);
    sweep(b, 0, 0.07, crisp ? 900 : 500, crisp ? 3200 : 1500, 1.5, 0.8, peakAt: 0.35);
    click(b, 0.045, 0.012, crisp ? 3000 : 1200, 2.5, 0.5);
    return finish(b, wet: 0.04, taps: [9, 17]);
  },
  'game_match': () {
    final b = Buf(0.30);
    note(b, 0.00, crisp ? 84 : 76, 0.65, 0.2);
    note(b, 0.07, crisp ? 88 : 80, 0.7, 0.2);
    note(b, 0.07, crisp ? 91 : 83, 0.4, 0.2);
    return finish(b, wet: 0.13);
  },
  'game_correct': () {
    final b = Buf(0.30);
    note(b, 0.00, crisp ? 84 : 76, 0.6, 0.18);
    note(b, 0.09, crisp ? 91 : 83, 0.85, 0.22);
    return finish(b, wet: 0.13);
  },
  'game_wrong': () {
    // gentle low buzz: two slightly detuned warm tones, beating, falling
    final b = Buf(0.22);
    tone(b, 0, 196, 165, 0.6, 0.2, attack: 0.012, h2: 0.4, h3: 0.15, trem: 14);
    tone(b, 0, 200, 168, 0.5, 0.2, attack: 0.012, h2: 0.3, h3: 0.1, trem: 14);
    return finish(b, wet: 0.05, taps: [15, 29]);
  },
  'game_line_clear': () {
    final b = Buf(0.55);
    sweep(b, 0, 0.26, 350, 3800, 1.3, 0.8, peakAt: 0.7);
    final n = [79, 84, 88, 91];
    for (int i = 0; i < n.length; i++) {
      note(b, 0.14 + i * 0.07, (n[i] + (crisp ? 0 : -3)).toDouble(), 0.7, 0.24);
    }
    return finish(b, wet: 0.14, taps: [23, 43, 67]);
  },
  'game_move': () {
    final b = Buf(0.04);
    if (crisp) {
      click(b, 0, 0.008, 2800, 3, 0.7);
    } else {
      note(b, 0, 72, 0.5, 0.025);
      click(b, 0, 0.006, 1200, 2, 0.35);
    }
    return finish(b);
  },
  'game_crash': () {
    final b = Buf(0.22);
    thud(b, 0, 0.2, 170, 48, 0.9);
    click(b, 0, 0.04, crisp ? 700 : 450, 0.8, 0.35);
    return finish(b, wet: 0.08, taps: [13, 29]);
  },
  'game_over': () {
    final b = Buf(0.70);
    final n = [76, 74, 71, 67];
    for (int i = 0; i < n.length; i++) {
      note(b, i * 0.15, (n[i] + (crisp ? 0 : -5)).toDouble(), 0.7, i == 3 ? 0.35 : 0.2);
    }
    return finish(b, wet: 0.16, taps: [29, 53, 79]);
  },
  'game_level_up': () {
    final b = Buf(0.60);
    final n = [72, 76, 79, 84, 88, 91];
    for (int i = 0; i < n.length; i++) {
      note(b, i * 0.065, (n[i] + (crisp ? 0 : -3)).toDouble(), 0.65, i == 5 ? 0.3 : 0.18);
    }
    note(b, 0.39, crisp ? 96 : 88, 0.35, 0.18);
    return finish(b, wet: 0.14, taps: [23, 47, 71]);
  },
  'game_coin': () {
    final b = Buf(0.25);
    note(b, 0.00, crisp ? 88 : 79, 0.6, 0.07);
    note(b, 0.06, crisp ? 95 : 86, 0.85, 0.2);
    return finish(b, wet: 0.08, taps: [11, 23]);
  },
};

void main() {
  int total = 0;
  for (final pack in ['soft', 'crisp']) {
    crisp = pack == 'crisp';
    final dir = Directory('assets/sounds/$pack')..createSync(recursive: true);
    for (final e in sounds.entries) {
      _seed = 12345 + e.key.codeUnits.fold<int>(0, (a, c) => a + c);
      final bytes = wav(e.value());
      File('${dir.path}/${e.key}.wav').writeAsBytesSync(bytes);
      total += bytes.length;
    }
  }
  print('Wrote ${sounds.length} sounds x 2 packs, $total bytes total.');
}
