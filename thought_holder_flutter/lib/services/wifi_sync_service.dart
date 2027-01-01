import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import '../ble_crypto.dart';
import '../ble_merge_engine.dart';
import '../database_helper.dart';
import '../direction/direction_data.dart';
import '../utils/today_list.dart';
import '../settings_service.dart';
import '../sync_identity.dart';
import '../utils/app_logger.dart';

/// Everything that is synced: ideas, buckets, deletions and bucket aliases.
class SyncSnapshot {
  final String deviceId;
  final String deviceName;
  final int schema;
  final List<Map<String, dynamic>> thoughts;
  final List<Map<String, dynamic>> buckets;
  final List<Map<String, dynamic>> tombstones;
  final List<Map<String, dynamic>> aliases;

  /// The long-term answers from setup; null if never written.
  final Map<String, Object>? direction;

  /// Which day each task was chosen for.
  final TodayMarks today;

  /// Which projects are goals: {'names': [...], 'at': ms}; null if never chosen.
  final Map<String, Object?>? goals;

  const SyncSnapshot({
    this.goals,
    this.direction,
    this.today = const {},
    required this.deviceId,
    required this.deviceName,
    required this.schema,
    required this.thoughts,
    required this.buckets,
    required this.tombstones,
    required this.aliases,
  });

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'schema': schema,
        'thoughts': thoughts,
        'buckets': buckets,
        'tombstones': tombstones,
        'aliases': aliases,
        if (direction != null) 'direction': direction,
        if (today.isNotEmpty) 'today': today,
        if (goals != null) 'goals': goals,
      };

  static List<Map<String, dynamic>> _rows(dynamic v) =>
      [for (final r in (v as List? ?? const [])) Map<String, dynamic>.from(r as Map)];

  factory SyncSnapshot.fromJson(Map<String, dynamic> j) => SyncSnapshot(
        deviceId: j['deviceId'] as String? ?? '',
        deviceName: j['deviceName'] as String? ?? 'Other device',
        schema: (j['schema'] as num?)?.toInt() ?? 0,
        thoughts: _rows(j['thoughts']),
        buckets: _rows(j['buckets']),
        tombstones: _rows(j['tombstones']),
        aliases: _rows(j['aliases']),
        direction: readDirection(j['direction']),
        today: readMarks(j['today']),
        goals: j['goals'] is Map ? Map<String, Object?>.from(j['goals'] as Map) : null,
      );
}

/// Where a device keeps its data. The real one is the app database; tests use a fake.
abstract class SyncStore {
  String get deviceId;
  String get deviceName;
  Future<SyncSnapshot> read();

  /// A restorable copy taken before anything changes.
  Future<void> backup();

  /// Replaces everything in one all-or-nothing step.
  Future<void> replaceWith(SyncSnapshot s);
}

class DbSyncStore implements SyncStore {
  final SettingsService settings;
  DbSyncStore(this.settings);

  @override
  String get deviceId => SyncIdentity.getDeviceId(settings);

  @override
  String get deviceName =>
      settings.deviceName.isNotEmpty ? settings.deviceName : SyncIdentity.defaultDeviceName();

  @override
  Future<SyncSnapshot> read() async {
    final db = await DatabaseHelper.instance.database;
    return SyncSnapshot(
      deviceId: deviceId,
      deviceName: deviceName,
      schema: await db.getVersion(),
      thoughts: await db.query('thoughts'),
      buckets: await db.query('buckets'),
      tombstones: await db.query('deleted_records'),
      aliases: await db.query('bucket_aliases'),
      direction: settings.directionData,
      today: settings.todayMarks,
      goals: settings.goalChoice == null
          ? null
          : {'names': settings.goalChoice!.toList(), 'at': settings.goalChoiceAt, 'under': settings.goalUnder},
    );
  }

  @override
  Future<void> backup() async {
    await DatabaseHelper.instance.createSyncSnapshot();
  }

  @override
  Future<void> replaceWith(SyncSnapshot s) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.delete('thoughts');
      await txn.delete('buckets');
      await txn.delete('deleted_records');
      await txn.delete('bucket_aliases');
      for (final t in s.thoughts) {
        await txn.insert('thoughts', t);
      }
      for (final b in s.buckets) {
        await txn.insert('buckets', b);
      }
      for (final d in s.tombstones) {
        await txn.insert('deleted_records', d);
      }
      for (final a in s.aliases) {
        await txn.insert('bucket_aliases', a);
      }
    });
    await settings.applyDirection(s.direction);
    await settings.applyTodayMarks(s.today);
    if (s.goals case {'names': final List names, 'at': final int at} when at > settings.goalChoiceAt) {
      await settings.setGoalChoice(names.cast<String>(), at: at);
      if (s.goals?['under'] case final Map under) {
        await settings.setAllGoalUnder(under.map((k, v) => MapEntry('$k', '$v')));
      }
    }
  }
}

class WifiSyncOutcome {
  final bool ok;
  final String message;
  final int received; // ideas new to this device
  final int sent; // ideas new to the other device
  final String peerName;
  const WifiSyncOutcome({
    required this.ok,
    required this.message,
    this.received = 0,
    this.sent = 0,
    this.peerName = '',
  });

  String get summary {
    if (!ok) return message;
    if (received == 0 && sent == 0) return 'Already in sync. Nothing changed.';
    final parts = <String>[
      if (received > 0) '$received new on this device',
      if (sent > 0) '$sent sent to $peerName',
    ];
    return '${parts.join(', ')}.';
  }
}

/// The one-time secret shown by the receiving device. It is also the encryption key
/// material, so nobody on the Wi-Fi who lacks it can read or inject anything.
class WifiSyncToken {
  // No 0/O/1/I so it is easy to read out and type.
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final Random _rng = Random.secure();

  /// "ABCDE-FGHJK" (50 bits).
  static String generate() {
    final c = [for (var i = 0; i < 10; i++) _alphabet[_rng.nextInt(_alphabet.length)]];
    return '${c.sublist(0, 5).join()}-${c.sublist(5).join()}';
  }

  /// Forgives spaces, dashes and lower case.
  static String normalize(String input) => input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static bool looksValid(String input) {
    final n = normalize(input);
    return n.length == 10 && n.split('').every(_alphabet.contains);
  }

  static String keyFor(String input) => BleCrypto.deriveKey(normalize(input), 'thoughtholder-wifi-sync-v1');
}

/// What the QR code carries: where to connect and the secret.
class WifiSyncAddress {
  final String host;
  final int port;
  final String token;
  const WifiSyncAddress(this.host, this.port, this.token);

  String toUri() => 'thoughtholder-sync://$host:$port/$token';

  static WifiSyncAddress? parse(String input) {
    final s = input.trim();
    final m = RegExp(r'^thoughtholder-sync://([^:/\s]+):(\d{1,5})/([A-Za-z0-9-]+)$').firstMatch(s);
    if (m == null) return null;
    final port = int.parse(m.group(2)!);
    if (port < 1 || port > 65535) return null;
    return WifiSyncAddress(m.group(1)!, port, m.group(3)!);
  }

  /// "192.168.1.5:51234" typed by hand.
  static ({String host, int port})? parseHostPort(String input) {
    final m = RegExp(r'^\s*([^:/\s]+):(\d{1,5})\s*$').firstMatch(input);
    if (m == null) return null;
    final port = int.parse(m.group(2)!);
    if (port < 1 || port > 65535) return null;
    return (host: m.group(1)!, port: port);
  }
}

/// Waits for the other device, merges both ways, and answers with the merged result.
/// Single use: it closes after one successful sync, 5 wrong codes, or when time runs out.
class WifiSyncHost {
  final SyncStore store;
  final Duration lifetime;
  final int maxFailures;
  static const int _maxBodyBytes = 64 * 1024 * 1024;

  WifiSyncHost(this.store, {this.lifetime = const Duration(minutes: 5), this.maxFailures = 5});

  HttpServer? _server;
  Timer? _expiry;
  final Completer<WifiSyncOutcome> _done = Completer<WifiSyncOutcome>();
  late final String token = WifiSyncToken.generate();
  late final String _key = WifiSyncToken.keyFor(token);
  int _failures = 0;
  bool _busy = false;

  int get port => _server?.port ?? 0;
  Future<WifiSyncOutcome> get outcome => _done.future;

  Future<void> start({InternetAddress? bindAddress}) async {
    _server = await HttpServer.bind(bindAddress ?? InternetAddress.anyIPv4, 0);
    _server!.listen(_handle, onError: (_) {});
    _expiry = Timer(lifetime, () => _finish(const WifiSyncOutcome(ok: false, message: 'Timed out. Open sync again to retry.')));
  }

  Future<void> stop() => _finish(const WifiSyncOutcome(ok: false, message: 'Sync cancelled.'));

  Future<void> _finish(WifiSyncOutcome o) async {
    _expiry?.cancel();
    final s = _server;
    _server = null;
    if (!_done.isCompleted) _done.complete(o);
    try {
      await s?.close(force: false);
    } catch (_) {}
  }

  Future<void> _reply(HttpResponse r, int code, [List<int>? body, String? text]) async {
    r.statusCode = code;
    if (text != null) {
      r.headers.contentType = ContentType.text;
      r.write(text);
    } else if (body != null) {
      r.headers.contentType = ContentType.binary;
      r.add(body);
    }
    await r.close();
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      if (req.method != 'POST' || req.uri.path != '/sync') {
        return _reply(res, 404);
      }
      if (_busy || _done.isCompleted) return _reply(res, 409, null, 'Busy');
      if (req.contentLength > _maxBodyBytes) return _reply(res, 413);

      _busy = true;
      final bytes = BytesBuilder(copy: false);
      var size = 0;
      await for (final chunk in req) {
        size += chunk.length;
        if (size > _maxBodyBytes) {
          _busy = false;
          return _reply(res, 413);
        }
        bytes.add(chunk);
      }

      Map<String, dynamic> remoteJson;
      try {
        final plain = BleCrypto.decryptData(bytes.takeBytes(), _key);
        remoteJson = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      } catch (_) {
        _busy = false;
        _failures++;
        await _reply(res, 403, null, 'Wrong code');
        if (_failures >= maxFailures) {
          await _finish(const WifiSyncOutcome(ok: false, message: 'Too many wrong codes, so sync was closed. Open it again to retry.'));
        }
        return;
      }

      final remote = SyncSnapshot.fromJson(remoteJson);
      final local = await store.read();
      if (remote.schema != local.schema) {
        _busy = false;
        return _reply(res, 409, null,
            'The two devices have different app versions. Update both to the same version, then try again.');
      }

      await store.backup();
      final result = BleMergeEngine.merge(
        localThoughts: local.thoughts,
        remoteThoughts: remote.thoughts,
        localBuckets: local.buckets,
        remoteBuckets: remote.buckets,
        localTombstones: local.tombstones,
        remoteTombstones: remote.tombstones,
        localAliases: local.aliases,
        remoteAliases: remote.aliases,
        coordinatorDeviceId: store.deviceId,
      );
      final merged = SyncSnapshot(
        deviceId: store.deviceId,
        deviceName: store.deviceName,
        schema: local.schema,
        thoughts: result.finalThoughts,
        buckets: result.finalBuckets,
        tombstones: result.finalTombstones,
        aliases: result.finalAliases,
        direction: newerDirection(local.direction, remote.direction),
        today: mergeMarks(local.today, remote.today),
        goals: ((remote.goals?['at'] as int?) ?? 0) > ((local.goals?['at'] as int?) ?? 0) ? remote.goals : local.goals,
      );
      await store.replaceWith(merged);

      final localIds = {for (final t in local.thoughts) t['id']};
      final remoteIds = {for (final t in remote.thoughts) t['id']};
      final mergedIds = {for (final t in merged.thoughts) t['id']};
      final reply = BleCrypto.encryptData(
        utf8.encode(jsonEncode({
          'snapshot': merged.toJson(),
          'addedToHost': mergedIds.difference(localIds).length,
        })),
        _key,
      );
      await _reply(res, 200, reply);
      await _finish(WifiSyncOutcome(
        ok: true,
        message: 'Synced with ${remote.deviceName}.',
        received: mergedIds.difference(localIds).length,
        sent: mergedIds.difference(remoteIds).length,
        peerName: remote.deviceName,
      ));
    } catch (e) {
      AppLogger.error('WifiSync', 'Host failed', e);
      _busy = false;
      try {
        await _reply(res, 500, null, 'Sync failed on the other device. Nothing was lost.');
      } catch (_) {}
    }
  }
}

/// Sends this device's data to a waiting host and applies the merged answer.
class WifiSyncClient {
  static Future<WifiSyncOutcome> sync({
    required SyncStore store,
    required String host,
    required int port,
    required String token,
    Duration connectTimeout = const Duration(seconds: 8),
    Duration requestTimeout = const Duration(seconds: 90),
  }) async {
    if (!WifiSyncToken.looksValid(token)) {
      return const WifiSyncOutcome(ok: false, message: 'The code should be 10 letters and numbers, like ABCDE-FGHJK.');
    }
    final key = WifiSyncToken.keyFor(token);
    final client = HttpClient()..connectionTimeout = connectTimeout;
    try {
      final local = await store.read();
      final body = BleCrypto.encryptData(utf8.encode(jsonEncode(local.toJson())), key);

      final req = await client.postUrl(Uri(scheme: 'http', host: host, port: port, path: '/sync'));
      req.headers.contentType = ContentType.binary;
      req.contentLength = body.length;
      req.add(body);
      final res = await req.close().timeout(requestTimeout);
      final data = BytesBuilder(copy: false);
      await for (final c in res.timeout(requestTimeout)) {
        data.add(c);
      }
      final bytes = data.takeBytes();

      if (res.statusCode == 403) {
        return const WifiSyncOutcome(ok: false, message: 'That code did not match. Check it and try again.');
      }
      if (res.statusCode == 409) {
        final msg = utf8.decode(bytes, allowMalformed: true);
        return WifiSyncOutcome(ok: false, message: msg.isEmpty ? 'The other device is busy.' : msg);
      }
      if (res.statusCode != 200) {
        return const WifiSyncOutcome(ok: false, message: 'The other device could not finish the sync. Nothing was changed.');
      }

      final json = jsonDecode(utf8.decode(BleCrypto.decryptData(bytes, key))) as Map<String, dynamic>;
      final merged = SyncSnapshot.fromJson(json['snapshot'] as Map<String, dynamic>);
      if (merged.schema != local.schema) {
        return const WifiSyncOutcome(ok: false, message: 'The two devices have different app versions. Update both, then try again.');
      }

      await store.backup();
      await store.replaceWith(merged);

      final localIds = {for (final t in local.thoughts) t['id']};
      final mergedIds = {for (final t in merged.thoughts) t['id']};
      return WifiSyncOutcome(
        ok: true,
        message: 'Synced with ${merged.deviceName}.',
        received: mergedIds.difference(localIds).length,
        sent: (json['addedToHost'] as num?)?.toInt() ?? 0,
        peerName: merged.deviceName,
      );
    } on SocketException {
      return const WifiSyncOutcome(
          ok: false,
          message: 'Could not reach the other device. Check both are on the same Wi-Fi and the code screen is still open.');
    } on TimeoutException {
      return const WifiSyncOutcome(ok: false, message: 'The other device did not answer in time. Try again.');
    } catch (e) {
      AppLogger.error('WifiSync', 'Client failed', e);
      return const WifiSyncOutcome(ok: false, message: 'Sync stopped. Nothing was lost. Try again.');
    } finally {
      client.close(force: true);
    }
  }
}

/// This device's usable Wi-Fi/LAN addresses, most likely first.
Future<List<String>> localLanAddresses() async {
  final out = <String>[];
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (a.isLinkLocal || a.isLoopback) continue;
        out.add(a.address);
      }
    }
  } catch (_) {}
  int rank(String ip) {
    if (ip.startsWith('192.168.')) return 0;
    if (ip.startsWith('10.')) return 1;
    if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip)) return 2;
    return 3;
  }

  out.sort((a, b) => rank(a).compareTo(rank(b)));
  return out;
}
