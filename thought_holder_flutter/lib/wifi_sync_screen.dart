import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'app_theme.dart';
import 'qr_scanner_widget.dart';
import 'services/wifi_sync_service.dart';
import 'settings_service.dart';
import 'thought_provider.dart';

enum _Mode { choose, hosting, joining }

/// Sync ideas between two of your own devices on the same Wi-Fi.
/// One device shows a code (or QR), the other enters or scans it. Both end up identical.
class WifiSyncScreen extends StatefulWidget {
  const WifiSyncScreen({super.key});

  @override
  State<WifiSyncScreen> createState() => _WifiSyncScreenState();
}

class _WifiSyncScreenState extends State<WifiSyncScreen> {
  _Mode _mode = _Mode.choose;

  // Hosting
  WifiSyncHost? _host;
  List<String> _addresses = [];
  String? _hostError;

  // Joining
  final _addressCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _busy = false;
  String? _inputError;

  WifiSyncOutcome? _result;

  bool get _canScan => !kIsWeb && !Platform.isWindows;

  @override
  void dispose() {
    _host?.stop();
    _addressCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  SyncStore _store() => DbSyncStore(context.read<SettingsService>());

  Future<void> _afterSync(WifiSyncOutcome o) async {
    if (!mounted) return;
    setState(() {
      _result = o;
      _busy = false;
    });
    if (o.ok) await context.read<ThoughtProvider>().loadAll();
  }

  bool _cancelled = false;

  Future<void> _startHosting() async {
    _cancelled = false;
    setState(() {
      _mode = _Mode.hosting;
      _result = null;
      _hostError = null;
    });
    try {
      final host = WifiSyncHost(_store());
      await host.start();
      final addrs = await localLanAddresses();
      if (!mounted) {
        host.stop();
        return;
      }
      setState(() {
        _host = host;
        _addresses = addrs;
      });
      final outcome = await host.outcome;
      _host = null;
      if (_cancelled) {
        if (mounted) setState(() => _mode = _Mode.choose);
        return;
      }
      await _afterSync(outcome);
    } catch (e) {
      if (mounted) {
        setState(() => _hostError =
            'Could not open sync on this device. If Windows asked about network access, allow it for Private networks, then try again.');
      }
    }
  }

  Future<void> _scan() async {
    final addr = await Navigator.of(context).push<WifiSyncAddress>(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(title: const Text('Scan the code')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: QrScannerWidget(
            onScanned: (raw) {
              final a = WifiSyncAddress.parse(raw);
              if (a != null) Navigator.of(ctx).pop(a);
            },
            onCancel: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    ));
    if (addr == null || !mounted) return;
    _addressCtrl.text = '${addr.host}:${addr.port}';
    _codeCtrl.text = addr.token;
    await _join();
  }

  Future<void> _join() async {
    final hp = WifiSyncAddress.parseHostPort(_addressCtrl.text);
    if (hp == null) {
      setState(() => _inputError = 'Type the address shown on the other device, like 192.168.1.5:51234.');
      return;
    }
    if (!WifiSyncToken.looksValid(_codeCtrl.text)) {
      setState(() => _inputError = 'The code is 10 letters and numbers, like ABCDE-FGHJK.');
      return;
    }
    setState(() {
      _inputError = null;
      _busy = true;
      _result = null;
    });
    final o = await WifiSyncClient.sync(store: _store(), host: hp.host, port: hp.port, token: _codeCtrl.text);
    await _afterSync(o);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context.watch<SettingsService>().theme);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: const Text('Sync my devices'),
        backgroundColor: colors.bg,
        foregroundColor: colors.text,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                if (_result != null) _resultCard(colors) else if (_mode == _Mode.choose) ..._choose(colors) else if (_mode == _Mode.hosting) ..._hosting(colors) else ..._joining(colors),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bigChoice(AppColors colors, IconData icon, String title, String body, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.line),
          ),
          child: Row(children: [
            Icon(icon, color: colors.gold, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: appFont(color: colors.text, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(body, style: appFont(color: colors.mute, fontSize: 13, height: 1.3)),
              ]),
            ),
            Icon(Icons.chevron_right, color: colors.mute),
          ]),
        ),
      ),
    );
  }

  List<Widget> _choose(AppColors colors) => [
        Text('Two taps, same Wi-Fi', style: appFont(color: colors.text, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Both devices end up with all your ideas, whichever one you started on. '
          'A safety backup is taken on both first.',
          style: appFont(color: colors.mute, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 20),
        _bigChoice(colors, Icons.qr_code_2, '1. Show a code on this device',
            'Do this on the first device, for example your laptop.', _startHosting),
        _bigChoice(
            colors,
            _canScan ? Icons.qr_code_scanner : Icons.keyboard_outlined,
            '2. Connect to the other device',
            _canScan ? 'On the second device, scan the code or type it.' : 'On the second device, type the address and code.',
            () => setState(() => _mode = _Mode.joining)),
        const SizedBox(height: 8),
        Text(
          'If Windows asks about network access, choose Private networks. '
          'Nothing leaves your Wi-Fi, and the code protects the transfer.',
          style: appFont(color: colors.mute, fontSize: 12, height: 1.4),
        ),
      ];

  List<Widget> _hosting(AppColors colors) {
    final host = _host;
    if (_hostError != null) {
      return [
        Text(_hostError!, style: appFont(color: colors.text, fontSize: 15, height: 1.4)),
        const SizedBox(height: 16),
        FilledButton(onPressed: _startHosting, child: const Text('Try again')),
      ];
    }
    if (host == null) {
      return [const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))];
    }
    final ip = _addresses.isNotEmpty ? _addresses.first : null;
    return [
      Text('Now, on your other device:', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text('Open Sync my devices, then connect using this.',
          style: appFont(color: colors.mute, fontSize: 14, height: 1.35)),
      const SizedBox(height: 16),
      if (ip != null)
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: QrImageView(
              data: WifiSyncAddress(ip, host.port, host.token).toUri(),
              size: 190,
              backgroundColor: Colors.white,
            ),
          ),
        ),
      const SizedBox(height: 16),
      _kv(colors, 'Address', ip == null ? 'No Wi-Fi found. Connect to Wi-Fi first.' : '$ip:${host.port}'),
      if (_addresses.length > 1) _kv(colors, 'Other addresses', _addresses.skip(1).map((a) => '$a:${host.port}').join('   ')),
      _kv(colors, 'Code', host.token, big: true),
      const SizedBox(height: 18),
      Row(children: [
        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 12),
        Expanded(child: Text('Waiting for the other device. This closes after 5 minutes.',
            style: appFont(color: colors.mute, fontSize: 13))),
      ]),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: () async {
          _cancelled = true;
          await host.stop();
        },
        child: const Text('Cancel'),
      ),
    ];
  }

  Widget _kv(AppColors colors, String k, String v, {bool big = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k.toUpperCase(), style: appFont(color: colors.mute, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
          const SizedBox(height: 2),
          SelectableText(v,
              style: appFont(
                  color: big ? colors.gold : colors.text,
                  fontSize: big ? 26 : 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: big ? 3 : 0)),
        ]),
      );

  List<Widget> _joining(AppColors colors) => [
        Text('Connect to the other device', style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Start with "Show a code" on the other device, then:',
            style: appFont(color: colors.mute, fontSize: 14, height: 1.35)),
        const SizedBox(height: 16),
        if (_canScan) ...[
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: Text('Scan the code', style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 14),
          Center(child: Text('or type it', style: appFont(color: colors.mute, fontSize: 13))),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _addressCtrl,
          keyboardType: TextInputType.url,
          autocorrect: false,
          style: appFont(color: colors.text, fontSize: 16),
          decoration: const InputDecoration(labelText: 'Address', hintText: '192.168.1.5:51234', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _codeCtrl,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          style: appFont(color: colors.text, fontSize: 18, letterSpacing: 2),
          decoration: const InputDecoration(labelText: 'Code', hintText: 'ABCDE-FGHJK', border: OutlineInputBorder()),
        ),
        if (_inputError != null) ...[
          const SizedBox(height: 8),
          Text(_inputError!, style: appFont(color: Colors.redAccent, fontSize: 13)),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _busy ? null : _join,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text('Sync now', style: appFont(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
      ];

  Widget _resultCard(AppColors colors) {
    final o = _result!;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(children: [
        Icon(o.ok ? Icons.check_circle : Icons.error_outline, color: o.ok ? colors.ok : Colors.redAccent, size: 64),
        const SizedBox(height: 14),
        Text(o.ok ? 'Synced' : 'Not synced',
            style: appFont(color: colors.text, fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(o.summary, textAlign: TextAlign.center, style: appFont(color: colors.mute, fontSize: 15, height: 1.4)),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: o.ok ? () => Navigator.of(context).pop() : () => setState(() {
                _result = null;
                _mode = _Mode.choose;
              }),
          child: Text(o.ok ? 'Done' : 'Try again'),
        ),
      ]),
    );
  }
}
