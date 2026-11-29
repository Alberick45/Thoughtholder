import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'settings_service.dart';
import 'app_theme.dart';
import 'widgets/keyboard_safe_sheet.dart';

/// Pulls a Groq key out of whatever was copied (spaces, quotes or a whole
/// sentence around it are fine). Returns null when there isn't one.
String? extractGroqKey(String? text) {
  if (text == null) return null;
  final m = RegExp(r'gsk_[A-Za-z0-9]{20,}').firstMatch(text);
  return m?.group(0);
}

class ConnectGroqModal extends StatefulWidget {
  const ConnectGroqModal({super.key});

  @override
  State<ConnectGroqModal> createState() => _ConnectGroqModalState();
}

class _ConnectGroqModalState extends State<ConnectGroqModal> with WidgetsBindingObserver {
  static const _signUpUrl = 'https://console.groq.com';
  static const _keysUrl = 'https://console.groq.com/keys';

  int _currentStep = 1; // 1 to 4
  final TextEditingController _keyController = TextEditingController();
  bool _isTesting = false;
  String? _statusMessage;
  bool _isSuccess = false;
  String? _linkNote; // shown under the link buttons if the browser would not open
  bool _canSaveAnyway = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyController.dispose();
    super.dispose();
  }

  /// Coming back from the browser: if a Groq key was just copied, grab it so
  /// nobody has to find the paste box themselves.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentStep >= 2) {
      _pasteFromClipboard(auto: true);
    }
  }

  Future<void> _pasteFromClipboard({bool auto = false}) async {
    final settings = context.read<SettingsService>();
    if (settings.hasGroqKey) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final key = extractGroqKey(data?.text);
    if (!mounted) return;
    if (key == null) {
      if (!auto) {
        setState(() {
          _isSuccess = false;
          _statusMessage =
              "I can't see a Groq key in what you copied. On the Groq page, press Copy next to your key, then try again.";
        });
      }
      return;
    }
    setState(() {
      _currentStep = 4;
      _keyController.text = key;
      _isSuccess = true;
      _statusMessage = 'Found your key. Press "Save and test".';
    });
  }

  Future<void> _launchUrl(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    if (opened) {
      setState(() => _linkNote = null);
      return;
    }
    // The browser would not open. Put the link on the clipboard so it can be pasted.
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(() => _linkNote =
        "I couldn't open your browser. The link is copied: open your browser, paste it in the address bar, and press go.\n$url");
  }

  Future<void> _saveAndTest(SettingsService settings, {bool force = false}) async {
    final rawKey = extractGroqKey(_keyController.text) ?? _keyController.text.trim();
    if (rawKey.isEmpty) return;

    if (!rawKey.startsWith('gsk_')) {
      setState(() {
        _isSuccess = false;
        _canSaveAnyway = false;
        _statusMessage =
            "That doesn't look like a Groq key. It starts with gsk_. Go back one step and press Copy next to your key.";
      });
      return;
    }

    if (force) {
      await settings.setGroqApiKey(rawKey);
      if (!mounted) return;
      setState(() {
        _isSuccess = true;
        _canSaveAnyway = false;
        _statusMessage = 'Key saved. It stays on this device.';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _statusMessage = null;
      _canSaveAnyway = false;
    });

    final result = await settings.probeGroqKey(rawKey);
    if (!mounted) return;

    if (result == 'ok') {
      await settings.setGroqApiKey(rawKey);
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _isSuccess = true;
        _statusMessage = 'Done! Voice notes will now turn into text. The key stays on this device.';
      });
    } else if (result == 'offline') {
      setState(() {
        _isTesting = false;
        _isSuccess = false;
        _canSaveAnyway = true;
        _statusMessage =
            "I couldn't reach Groq to check it (no internet?). If you're sure you copied it right, you can save it anyway.";
      });
    } else {
      setState(() {
        _isTesting = false;
        _isSuccess = false;
        _statusMessage =
            "Groq didn't accept that key. Make a new one on the Groq page (Create API Key) and copy it again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);

    return KeyboardSafeSheet(
      backgroundColor: colors.card,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      border: Border.all(color: colors.line, width: 2),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: colors.mute),
                  tooltip: 'Close',
                ),
                Expanded(
                  child: Text(
                    'Connect Groq for voice',
                    style: appFont(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: colors.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'The key powers voice transcription (and any AI suggestions). Typing works without it.',
              style: appFont(
                fontSize: 15,
                color: colors.mute,
              ),
            ),
            const SizedBox(height: 16),

            // 4-Step Progress Bar
            Row(
              children: List.generate(4, (index) {
                final stepNum = index + 1;
                final isActive = stepNum <= _currentStep;
                return Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: isActive ? colors.gold : colors.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            // Step Content Box
            Container(
              decoration: BoxDecoration(
                color: colors.bg,
                border: Border.all(color: colors.line, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(18),
              child: _buildStepBody(settings, colors),
            ),
            const SizedBox(height: 16),

            // Navigation Buttons (Back / Next / Skip)
            Row(
              children: [
                if (_currentStep > 1) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _currentStep--;
                          _statusMessage = null;
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.line, width: 2),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Back',
                        style: appFont(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colors.text,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                if (_currentStep < 4) ...[
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _currentStep++;
                          _statusMessage = null;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.gold,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Next',
                        style: appFont(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Skip for now',
                  style: appFont(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.gold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linkButton(AppColors colors, IconData icon, String label, String url) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ElevatedButton.icon(
        onPressed: () => _launchUrl(url),
        icon: Icon(icon, size: 20, color: Colors.black),
        label: Text(label, style: appFont(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black)),
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.gold,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: url));
          if (!mounted) return;
          setState(() => _linkNote = 'Link copied. Paste it into your browser: $url');
        },
        icon: Icon(Icons.copy, size: 16, color: colors.mute),
        label: Text('Copy the link instead', style: appFont(fontSize: 14, color: colors.mute)),
      ),
      if (_linkNote != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SelectableText(_linkNote!, style: appFont(fontSize: 13, color: colors.text, height: 1.35)),
        ),
    ]);
  }

  Widget _stepHead(AppColors colors, String step, String title, String body) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(step, style: appFont(fontSize: 14, fontWeight: FontWeight.bold, color: colors.gold)),
      const SizedBox(height: 6),
      Text(title, style: appFont(fontSize: 19, fontWeight: FontWeight.bold, color: colors.text)),
      const SizedBox(height: 8),
      Text(body, style: appFont(fontSize: 16, color: colors.mute, height: 1.4)),
    ]);
  }

  Widget _buildStepBody(SettingsService settings, AppColors colors) {
    switch (_currentStep) {
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _stepHead(
            colors,
            'Step 1 of 4',
            'Make a free Groq account',
            'Press the button. A web page opens. Choose "Continue with Google" (or your email) to sign up. '
                'It is free and needs no card. When you are in, come back here and press Next.',
          ),
          const SizedBox(height: 14),
          _linkButton(colors, Icons.open_in_new, 'Open Groq', _signUpUrl),
        ]);

      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _stepHead(
            colors,
            'Step 2 of 4',
            'Make your key',
            'Press the button to open the keys page. Press "Create API Key", type any name like ThoughtHolder, '
                'and press Submit. A key appears.',
          ),
          const SizedBox(height: 14),
          _linkButton(colors, Icons.vpn_key_outlined, 'Open the keys page', _keysUrl),
        ]);

      case 3:
        return _stepHead(
          colors,
          'Step 3 of 4',
          'Copy the key',
          'Press "Copy" next to the key (it starts with gsk_). Groq only shows it once, so copy it before closing the box. '
              'Then come back to this app. I will pick it up for you.',
        );

      case 4:
      default:
        final hasKey = settings.hasGroqKey;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Step 4 of 4', style: appFont(fontSize: 14, fontWeight: FontWeight.bold, color: colors.gold)),
            const SizedBox(height: 6),
            Text(hasKey ? 'You are all set' : 'Paste it here',
                style: appFont(fontSize: 19, fontWeight: FontWeight.bold, color: colors.text)),
            const SizedBox(height: 8),
            Text(
              hasKey ? 'Voice notes now turn into text.' : 'Your key stays on this device.',
              style: appFont(fontSize: 15, color: colors.mute),
            ),
            const SizedBox(height: 14),
            if (hasKey) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.line),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF5FD282), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Saved: ${settings.maskedGroqApiKey}',
                        style: appFont(fontSize: 15, color: colors.text),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await settings.removeGroqApiKey();
                  setState(() {
                    _statusMessage = null;
                  });
                },
                icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFFF8A80)),
                label: Text(
                  'Remove key',
                  style: appFont(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFFFF8A80)),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFF8A80)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ] else ...[
              OutlinedButton.icon(
                onPressed: _pasteFromClipboard,
                icon: Icon(Icons.content_paste, size: 18, color: colors.gold),
                label: Text('Paste my copied key',
                    style: appFont(fontSize: 16, fontWeight: FontWeight.bold, color: colors.gold)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colors.gold),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _keyController,
                style: appFont(fontSize: 16, color: colors.text),
                decoration: InputDecoration(
                  hintText: 'or paste here: gsk_...',
                  hintStyle: appFont(fontSize: 16, color: colors.mute),
                  filled: true,
                  fillColor: colors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.line, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.gold, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _isTesting ? null : () => _saveAndTest(settings),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isTesting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : Text(
                        'Save and test',
                        style: appFont(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black),
                      ),
              ),
              if (_canSaveAnyway)
                TextButton(
                  onPressed: () => _saveAndTest(settings, force: true),
                  child: Text('Save it anyway', style: appFont(fontSize: 15, color: colors.gold, fontWeight: FontWeight.bold)),
                ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isSuccess ? colors.goldBg : const Color(0x22FF8A80),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _isSuccess ? colors.gold : colors.bad),
                ),
                child: Text(
                  _statusMessage!,
                  style: appFont(
                    fontSize: 14,
                    color: _isSuccess ? colors.gold : colors.bad,
                  ),
                ),
              ),
            ],
          ],
        );
    }
  }
}

/// Voice notes are turned into text by Groq, which needs a free key. Say so plainly
/// (instead of a vague "will be added when Groq is available") and offer the setup.
/// Returns true if a key is saved by the time this closes.
Future<bool> showGroqKeyNeeded(BuildContext context) async {
  final settings = context.read<SettingsService>();
  final colors = AppColors.of(settings.theme);
  final setUp = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.card,
      title: Text('Voice notes need a free Groq key',
          style: appFont(color: colors.text, fontWeight: FontWeight.w800, fontSize: 18)),
      content: Text(
        'Groq is the service that turns your voice into text. It is free and takes about two minutes to set up.\n\n'
        'Your recording is safe. Once a key is added, it is turned into text automatically.',
        style: appFont(color: colors.mute, fontSize: 14, height: 1.4),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Set it up')),
      ],
    ),
  );
  if (setUp != true || !context.mounted) return settings.hasGroqKey;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ConnectGroqModal(),
  );
  return settings.hasGroqKey;
}
