import 'dart:io';
import 'services/app_identity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'settings_service.dart';

/// Manages desktop-specific integrations:
/// 1. System Tray icon & background daemon behavior
/// 2. Global Hotkey (Ctrl+Shift+B) to summon capture widget & record immediately
/// 3. Window Manager (minimize/close to tray, always-on-top popup)
/// 4. Launch at Windows Startup
class DesktopManager with WindowListener, TrayListener {
  static final DesktopManager instance = DesktopManager._();
  DesktopManager._();

  SettingsService? _settingsService;

  /// Writes one line per window event (shown, hidden, quit) to window_events.log
  /// in the app data folder, newest last, trimmed to 200 lines. If the window ever
  /// reopens by itself, the line before it says why.
  Future<void> logWindowEvent(String reason) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/window_events.log');
      final lines = await f.exists() ? await f.readAsLines() : <String>[];
      lines.add('${DateTime.now().toIso8601String()}  $reason');
      final keep = lines.length > 200 ? lines.sublist(lines.length - 200) : lines;
      await f.writeAsString('${keep.join('\n')}\n');
    } catch (_) {}
  }

  bool _initialized = false;
  String _trayIconPath = '';

  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  static bool get isWindows => !kIsWeb && Platform.isWindows;

  Future<void> init(SettingsService settingsService) async {
    if (!isDesktop || _initialized) return;
    _settingsService = settingsService;
    _initialized = true;
    logWindowEvent('app started');

    try {
      // 1. Initialize Window Manager
      await windowManager.ensureInitialized();
      const windowOptions = WindowOptions(
        size: Size(1100, 720),
        minimumSize: Size(480, 560),
        center: true,
        backgroundColor: Color(0xFF0E0E10),
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.normal,
        title: 'ThoughtHolder',
      );

      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.setPreventClose(true);
        try {
          final iconPath = await _resolveIconPath();
          if (iconPath.isNotEmpty) {
            await windowManager.setIcon(iconPath);
          }
        } catch (_) {}
        await windowManager.show();
        await windowManager.focus();
      });
      windowManager.addListener(this);

      // 2. Initialize Launch at Startup
      launchAtStartup.setup(
        appName: 'ThoughtHolder',
        appPath: Platform.resolvedExecutable,
        packageName: 'com.example.thoughtholder',
      );

      // Synchronize with stored setting if previously set
      if (_settingsService?.launchAtStartup == true) {
        final isEnabled = await launchAtStartup.isEnabled();
        if (!isEnabled) {
          await launchAtStartup.enable();
        }
      }

      // 3. Initialize System Tray
      await _initSystemTray();

      // 4. Initialize Global Hotkey (Ctrl + Shift + B)
      await _initGlobalHotKey();
    } catch (e) {
      debugPrint('[DesktopManager] Init warning: $e');
    }
  }

  Future<void> _initSystemTray() async {
    try {
      trayManager.addListener(this);

      // Prepare tray icon path
      _trayIconPath = await _resolveIconPath();
      if (_trayIconPath.isNotEmpty) {
        await trayManager.setIcon(_trayIconPath);
      }
      await trayManager.setToolTip(AppIdentity.trayTooltip('Ctrl+Shift+B'));
      await updateContextMenu();
    } catch (e) {
      debugPrint('[DesktopManager] Tray init warning: $e');
    }
  }

  Future<String> _resolveIconPath() async {
    try {
      // If runner resource exists directly (dev mode)
      final localDev = File('windows/runner/resources/app_icon.ico');
      if (await localDev.exists()) {
        return localDev.absolute.path;
      }

      // Check adjacent to executable (packaged release)
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final exeIcon = File('$exeDir/data/flutter_assets/assets/app_icon.ico');
      if (await exeIcon.exists()) {
        return exeIcon.absolute.path;
      }

      // Extract from Flutter asset bundle to app support dir as guaranteed fallback
      final supportDir = await getApplicationSupportDirectory();
      final targetFile = File('${supportDir.path}/app_tray_icon.ico');
      try {
        final byteData = await rootBundle.load('assets/app_icon.ico');
        await targetFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      } catch (_) {}
      return targetFile.path;
    } catch (_) {
      return 'windows/runner/resources/app_icon.ico';
    }
  }

  Future<void> updateContextMenu() async {
    try {
      final isStartup = await launchAtStartup.isEnabled();
      final menu = Menu(
        items: [
          MenuItem(
            key: 'whats_next',
            label: "What's next? (Ctrl+Shift+N)",
          ),
          MenuItem(
            key: 'quick_record',
            label: 'Open Capture (Ctrl+Shift+B)',
          ),
          MenuItem(
            key: 'lost',
            label: 'Lost? See what to do (Ctrl+Shift+H)',
          ),
          MenuItem.separator(),
          MenuItem(
            key: 'show_app',
            label: 'Open ThoughtHolder',
          ),
          MenuItem(
            key: 'hide_app',
            label: 'Minimize to Tray',
          ),
          MenuItem.separator(),
          MenuItem.checkbox(
            key: 'toggle_startup',
            label: 'Launch at Startup',
            checked: isStartup,
          ),
          MenuItem.separator(),
          MenuItem(
            key: 'exit_app',
            label: 'Exit ThoughtHolder',
          ),
        ],
      );
      await trayManager.setContextMenu(menu);
    } catch (e) {
      debugPrint('[DesktopManager] updateContextMenu warning: $e');
    }
  }

  VoidCallback? onLostHotKey;

  /// True while the window is shrunk to the small "What's next?" card.
  final ValueNotifier<bool> miniMode = ValueNotifier(false);
  Rect? _bounds;
  bool _wasShown = false;
  bool _wasMaximized = false;

  Future<void> showMini() async {
    if (!isDesktop || miniMode.value) return;
    logWindowEvent('show: what is next card');
    try {
      final minimized = await windowManager.isMinimized();
      _wasShown = await windowManager.isVisible() && !minimized;
      if (minimized) await windowManager.restore();
      _wasMaximized = await windowManager.isMaximized();
      if (_wasMaximized) await windowManager.unmaximize();
      _bounds = await windowManager.getBounds();
      miniMode.value = true;
      // Shown before resizing: resizing a hidden window can leave clicks out of line.
      await windowManager.show();
      await windowManager.setMinimumSize(const Size(360, 400));
      await windowManager.setSize(const Size(440, 560));
      await windowManager.center();
      await windowManager.setAlwaysOnTop(true);
      await windowManager.focus();
    } catch (e) {
      debugPrint('[DesktopManager] showMini error: $e');
    }
  }

  /// Puts the window back. Unless [keepOpen], it goes back to the tray if that
  /// is where it was.
  Future<void> closeMini({bool keepOpen = false}) async {
    if (!miniMode.value) return;
    try {
      if (!keepOpen && !_wasShown) await windowManager.hide();
      await windowManager.setAlwaysOnTop(false);
      miniMode.value = false;
      await windowManager.setMinimumSize(const Size(480, 560));
      if (_bounds != null) await windowManager.setBounds(_bounds!);
      if (_wasMaximized && (keepOpen || _wasShown)) await windowManager.maximize();
    } catch (e) {
      miniMode.value = false;
      debugPrint('[DesktopManager] closeMini error: $e');
    }
  }

  Future<void> _initGlobalHotKey() async {
    try {
      await hotKeyManager.unregisterAll();
      final captureKey = HotKey(
        key: PhysicalKeyboardKey.keyB,
        modifiers: [HotKeyModifier.control, HotKeyModifier.shift],
        scope: HotKeyScope.system,
      );
      await hotKeyManager.register(
        captureKey,
        keyDownHandler: (hotKey) {
          debugPrint('[DesktopManager] Global hotkey Ctrl+Shift+B triggered');
          popupAndRecord();
        },
      );

      await hotKeyManager.register(
        HotKey(
          key: PhysicalKeyboardKey.keyN,
          modifiers: [HotKeyModifier.control, HotKeyModifier.shift],
          scope: HotKeyScope.system,
        ),
        keyDownHandler: (_) => showMini(),
      );

      final lostKey = HotKey(
        key: PhysicalKeyboardKey.keyH,
        modifiers: [HotKeyModifier.control, HotKeyModifier.shift],
        scope: HotKeyScope.system,
      );
      await hotKeyManager.register(
        lostKey,
        keyDownHandler: (hotKey) {
          debugPrint('[DesktopManager] Global hotkey Ctrl+Shift+H triggered');
          showAndFocus(reason: 'lost hotkey');
          onLostHotKey?.call();
        },
      );
    } catch (e) {
      debugPrint('[DesktopManager] Hotkey registration error: $e');
    }
  }

  /// Pops up the window and brings it to front in Capture idle state.
  Future<void> popupAndRecord() async {
    if (!isDesktop) return;
    logWindowEvent('show: global hotkey');
    await closeMini(keepOpen: true);
    try {
      final isVisible = await windowManager.isVisible();
      if (!isVisible) {
        await windowManager.show();
      }
      final isMin = await windowManager.isMinimized();
      if (isMin) {
        await windowManager.restore();
      }

      await windowManager.focus();
      // UPDATE 5 Section A: Opens Capture in idle state, never auto-records.
    } catch (e) {
      debugPrint('[DesktopManager] popupAndRecord error: $e');
    }
  }

  Future<void> showAndFocus({String reason = 'tray or notification click'}) async {
    if (!isDesktop) return;
    logWindowEvent('show: $reason');
    await closeMini(keepOpen: true);
    try {
      final isVisible = await windowManager.isVisible();
      if (!isVisible) {
        await windowManager.show();
      }
      final isMin = await windowManager.isMinimized();
      if (isMin) {
        await windowManager.restore();
      }
      await windowManager.focus();
    } catch (e) {
      debugPrint('[DesktopManager] showAndFocus error: $e');
    }
  }

  Future<void> hideToTray() async {
    if (!isDesktop) return;
    logWindowEvent('hide: to tray');
    try {
      await windowManager.hide();
    } catch (e) {
      debugPrint('[DesktopManager] hideToTray error: $e');
    }
  }

  Future<void> toggleLaunchAtStartup(bool enable) async {
    if (!isDesktop) return;
    try {
      if (enable) {
        await launchAtStartup.enable();
      } else {
        await launchAtStartup.disable();
      }
      await _settingsService?.setLaunchAtStartup(enable);
      await updateContextMenu();
    } catch (e) {
      debugPrint('[DesktopManager] toggleLaunchAtStartup error: $e');
    }
  }

  Future<void> quitApp() async {
    await logWindowEvent('quit');
    try {
      await hotKeyManager.unregisterAll();
      await trayManager.destroy();
      await windowManager.destroy();
    } catch (_) {}
    exit(0);
  }

  // --- WindowListener Callbacks ---

  /// Minimising the app leaves the small card as a reminder. Minimising the
  /// card itself really minimises.
  @override
  void onWindowMinimize() async {
    if (miniMode.value || !(_settingsService?.miniOnMinimize ?? false)) return;
    await showMini();
  }

  @override
  void onWindowClose() async {
    if (miniMode.value) return closeMini(); // the X closes the small card only
    final closeToTray = _settingsService?.closeToTray ?? true;
    logWindowEvent('close button pressed (closeToTray=$closeToTray)');
    if (closeToTray) {
      await windowManager.hide();
    } else {
      await quitApp();
    }
  }

  @override
  void onWindowFocus() {
    // Normal focus resumed
  }

  // --- TrayListener Callbacks ---

  @override
  void onTrayIconMouseDown() async {
    await showAndFocus();
  }

  @override
  void onTrayIconRightMouseDown() async {
    await trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'whats_next':
        await showMini();
        break;
      case 'quick_record':
        await popupAndRecord();
        break;
      case 'lost':
        await showAndFocus(reason: 'tray lost');
        onLostHotKey?.call();
        break;
      case 'show_app':
        await showAndFocus();
        break;
      case 'hide_app':
        await hideToTray();
        break;
      case 'toggle_startup':
        final isCurrentlyEnabled = await launchAtStartup.isEnabled();
        await toggleLaunchAtStartup(!isCurrentlyEnabled);
        break;
      case 'exit_app':
        await quitApp();
        break;
    }
  }
}
