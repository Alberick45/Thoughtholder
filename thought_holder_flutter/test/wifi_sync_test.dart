import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/direction/direction_data.dart';
import 'package:thought_holder_flutter/services/wifi_sync_service.dart';
import 'package:thought_holder_flutter/sync_identity.dart';

class _Store implements SyncStore {
  @override
  final String deviceId;
  @override
  final String deviceName;
  final int schema;
  List<Map<String, dynamic>> thoughts;
  List<Map<String, dynamic>> buckets = [];
  int backups = 0;
  Map<String, Object>? direction;

  _Store(this.deviceId, this.deviceName, this.thoughts, {this.schema = 8});

  @override
  Future<SyncSnapshot> read() async => SyncSnapshot(
        deviceId: deviceId,
        deviceName: deviceName,
        schema: schema,
        thoughts: thoughts,
        buckets: buckets,
        tombstones: const [],
        aliases: const [],
        direction: direction,
      );

  @override
  Future<void> backup() async => backups++;

  @override
  Future<void> replaceWith(SyncSnapshot s) async {
    thoughts = s.thoughts;
    buckets = s.buckets;
    direction = newerDirection(direction, s.direction);
  }

  Set<Object?> get ids => {for (final t in thoughts) t['id']};
}

Map<String, dynamic> _idea(String id, String text, String node) => {
      'id': id,
      'content': text,
      'title': text,
      'created_at': DateTime.now().millisecondsSinceEpoch - (id.hashCode.abs() % 100000000),
      'updated_at': Hlc.now(node).toString(),
      'updated_by': node,
      'bucket': null,
    };

void main() {
  group('token and address', () {
    test('tokens are 10 easy characters and forgive typing style', () {
      final t = WifiSyncToken.generate();
      expect(RegExp(r'^[A-Z2-9]{5}-[A-Z2-9]{5}$').hasMatch(t), isTrue);
      expect(WifiSyncToken.looksValid(t), isTrue);
      expect(WifiSyncToken.looksValid(t.toLowerCase().replaceAll('-', ' ')), isTrue);
      expect(WifiSyncToken.keyFor(t), WifiSyncToken.keyFor(t.toLowerCase()));
      expect(WifiSyncToken.looksValid('short'), isFalse);
      expect(WifiSyncToken.generate(), isNot(t));
    });

    test('QR address round-trips and rejects junk', () {
      const a = WifiSyncAddress('192.168.1.20', 51234, 'ABCDE-FGHJK');
      final back = WifiSyncAddress.parse(a.toUri())!;
      expect((back.host, back.port, back.token), ('192.168.1.20', 51234, 'ABCDE-FGHJK'));
      expect(WifiSyncAddress.parse('https://example.com'), isNull);
      expect(WifiSyncAddress.parse('thoughtholder-sync://x:99999/ABCDE-FGHJK'), isNull);
      expect(WifiSyncAddress.parseHostPort('192.168.1.20:51234')?.port, 51234);
      expect(WifiSyncAddress.parseHostPort('nonsense'), isNull);
    });
  });

  group('sync over loopback', () {
    late _Store laptop;
    late _Store phone;
    late WifiSyncHost host;

    setUp(() async {
      laptop = _Store('laptop-id', 'Laptop', [_idea('a1', 'laptop idea one', 'laptop-id'), _idea('a2', 'laptop idea two', 'laptop-id')]);
      phone = _Store('phone-id', 'Phone', [_idea('b1', 'phone only idea', 'phone-id')]);
      host = WifiSyncHost(laptop);
      await host.start(bindAddress: InternetAddress.loopbackIPv4);
    });

    tearDown(() async => host.stop());

    test('both devices end up with everything, and both are backed up first', () async {
      final r = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: host.token);
      expect(r.ok, isTrue, reason: r.message);
      expect(phone.ids, {'a1', 'a2', 'b1'});
      expect(laptop.ids, {'a1', 'a2', 'b1'});
      expect(r.received, 2); // phone gained the two laptop ideas
      expect(r.sent, 1); // laptop gained the phone idea
      expect(phone.backups, 1);
      expect(laptop.backups, 1);

      final h = await host.outcome;
      expect(h.ok, isTrue);
      expect(h.received, 1);
      expect(h.sent, 2);
    });

    test('the newer long-term answers reach both, and a blank side erases nothing', () async {
      phone.direction = {'want': 'be free', 'future': '', 'at': 10};
      await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: host.token);
      await host.outcome;
      expect(laptop.direction?['want'], 'be free');
      expect(phone.direction?['want'], 'be free');
      expect(newerDirection({'want': 'old', 'future': '', 'at': 1}, phone.direction)?['want'], 'be free');
      expect(readDirection({'want': 'x' * 3000, 'future': '', 'at': 5}), isNull);
    });

    test('a wrong code changes nothing and is reported plainly', () async {
      final r = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: 'AAAAA-AAAAA');
      expect(r.ok, isFalse);
      expect(r.message, contains('did not match'));
      expect(phone.ids, {'b1'});
      expect(laptop.ids, {'a1', 'a2'});
      expect(laptop.backups, 0);
    });

    test('a malformed code is caught before any network call', () async {
      final r = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: '123');
      expect(r.ok, isFalse);
      expect(r.message, contains('10 letters'));
    });

    test('five wrong codes close the door, even for the right code afterwards', () async {
      for (var i = 0; i < 5; i++) {
        await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: 'AAAAA-AAAAA');
      }
      final h = await host.outcome;
      expect(h.ok, isFalse);
      expect(h.message, contains('Too many wrong codes'));
      final r = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: host.token);
      expect(r.ok, isFalse);
      expect(phone.ids, {'b1'});
    });

    test('different app versions are refused with a clear message', () async {
      final old = _Store('old-id', 'Old phone', [_idea('c1', 'old', 'old-id')], schema: 7);
      final r = await WifiSyncClient.sync(store: old, host: '127.0.0.1', port: host.port, token: host.token);
      expect(r.ok, isFalse);
      expect(r.message, contains('different app versions'));
      expect(laptop.ids, {'a1', 'a2'});
      expect(laptop.backups, 0);
    });

    test('works only once: a second sync after success is refused', () async {
      final first = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: host.token);
      expect(first.ok, isTrue);
      await host.outcome;
      final second = await WifiSyncClient.sync(store: phone, host: '127.0.0.1', port: host.port, token: host.token);
      expect(second.ok, isFalse);
    });
  });

  test('an unreachable device gives a helpful message, not a crash', () async {
    final s = _Store('x', 'X', []);
    final r = await WifiSyncClient.sync(
        store: s, host: '127.0.0.1', port: 1, token: 'ABCDE-FGHJK', connectTimeout: const Duration(seconds: 2));
    expect(r.ok, isFalse);
    expect(r.message, contains('same Wi-Fi'));
  });

  test('host times out by itself', () async {
    final h = WifiSyncHost(_Store('x', 'X', []), lifetime: const Duration(milliseconds: 200));
    await h.start(bindAddress: InternetAddress.loopbackIPv4);
    final o = await h.outcome;
    expect(o.ok, isFalse);
    expect(o.message, contains('Timed out'));
  });
}
