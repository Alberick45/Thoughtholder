import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/sound_service.dart';

void main() {
  for (final pack in ['soft', 'crisp']) {
    for (final event in SoundEvent.values) {
      test('$pack/${event.name} is a valid quiet-enough WAV', () {
        final name = SoundService.instance.getFileNameForEvent(event);
        final file = File('assets/sounds/$pack/$name');
        expect(file.existsSync(), isTrue, reason: '${file.path} missing');
        final bytes = file.readAsBytesSync();
        final bd = ByteData.sublistView(Uint8List.fromList(bytes));
        String tag(int o) => String.fromCharCodes(bytes.sublist(o, o + 4));
        expect(tag(0), 'RIFF');
        expect(tag(8), 'WAVE');
        expect(tag(12), 'fmt ');
        expect(bd.getUint16(20, Endian.little), 1, reason: 'PCM');
        expect(bd.getUint16(22, Endian.little), 1, reason: 'mono');
        expect(bd.getUint32(24, Endian.little), 44100);
        expect(bd.getUint16(34, Endian.little), 16);
        expect(tag(36), 'data');
        final len = bd.getUint32(40, Endian.little);
        expect(len, greaterThan(0));
        expect(44 + len, lessThanOrEqualTo(bytes.length));
        final n = len ~/ 2;
        int peak = 0;
        for (int i = 0; i < n; i++) {
          final v = bd.getInt16(44 + i * 2, Endian.little).abs();
          if (v > peak) peak = v;
        }
        expect(peak, greaterThan(1000), reason: 'not silent');
        expect(peak / 32768.0, lessThanOrEqualTo(0.95));
        final last = bd.getInt16(44 + (n - 1) * 2, Endian.little).abs();
        expect(last / 32768.0, lessThan(0.01), reason: 'tail must fade out');
      });
    }
  }
}
