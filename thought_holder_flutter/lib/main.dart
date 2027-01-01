import 'dart:async';
import 'utils/app_toast.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:google_fonts/google_fonts.dart';
import 'thought_provider.dart';
import 'capture_screen.dart';
import 'today_screen.dart';
import 'services/board_filler.dart';
import 'widgets/goal_link_dialog.dart';
import 'widgets/plan_day_sheet.dart';
import 'library_screen.dart';
import 'games/games_menu_screen.dart';
import 'settings_modal.dart';
import 'google_drive_service.dart';
import 'sender_service.dart';
import 'receiver_service.dart';
import 'settings_service.dart';
import 'history_service.dart';
import 'gamification_provider.dart';
import 'services/gamification_service.dart';
import 'navigation_service.dart';
import 'app_theme.dart';
import 'package:home_widget/home_widget.dart';
import 'desktop_manager.dart';
import 'services/windows_companion_service.dart';

import 'background_recording_service.dart';
import 'notification_service.dart';
import 'sound_service.dart';
import 'direction/direction_screen.dart';
import 'widgets/mini_next.dart';
import 'starter_buckets_screen.dart';
import 'utils/global_error_handler.dart';
import 'services/self_check_service.dart';
import 'settings/diagnostics_screen.dart';
import 'widgets/swipe_tabs.dart';
import 'widgets/help_sheet.dart';
import 'services/app_update_service.dart';
import 'services/backup_service.dart';
import 'services/database_migration_service.dart';
import 'widgets/migration_failure_screen.dart';
import 'widgets/update_sheets.dart';
import 'utils/pointer_style.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GlobalErrorHandler.init();

  // Initialize SQLite FFI for Desktop platforms (Windows / Linux)
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Initialize Hive in the app-specific support directory to avoid
  // lock conflicts between debug and installed (MSIX) instances.
  final appSupportDir = await getApplicationSupportDirectory();
  await Hive.initFlutter(appSupportDir.path);

  // Initialize BLE & core settings services
  final settingsService = SettingsService();
  await settingsService.init();

  final historyService = HistoryService();
  await historyService.init();

  final senderService = SenderService();
  final receiverService = ReceiverService(settingsService, historyService);

  // Initialize Desktop Manager (System tray, global hotkey Ctrl+Shift+B, window close-to-tray, startup)
  if (DesktopManager.isDesktop) {
    await DesktopManager.instance.init(settingsService);
  }

  // Initialize SoundService (preloads feedback tones for low latency)
  await SoundService.instance.preload();

  // Initialize Gamification & Daily Goals
  await GamificationService.instance.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThoughtProvider()),
        ChangeNotifierProvider(create: (_) => GamificationProvider()),
        ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
        ChangeNotifierProvider(create: (_) => NavigationNotifier()),
        ChangeNotifierProvider(create: (_) => BackgroundRecordingService()),
        ChangeNotifierProvider(create: (_) => NotificationService()),
        ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ChangeNotifierProvider<SoundService>.value(value: SoundService.instance),
        ChangeNotifierProvider<AppUpdateService>.value(value: AppUpdateService.instance),
        Provider<GoogleDriveService>(create: (_) => GoogleDriveService()),
        Provider<HistoryService>.value(value: historyService),
        Provider<SenderService>.value(value: senderService),
        Provider<ReceiverService>.value(value: receiverService),
      ],
      child: const ThoughtHolderApp(),
    ),
  );
}

class ThoughtHolderApp extends StatelessWidget {
  const ThoughtHolderApp({super.key});

  @override
  Widget build(BuildContext context) {
    if (DatabaseMigrationService.instance.migrationError != null) {
      return MigrationFailureScreen(
        backupPath: DatabaseMigrationService.instance.lastSafeBackupPath ?? '',
        errorMessage: DatabaseMigrationService.instance.migrationError,
      );
    }

    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);

    // Mouse pointer choices (they only matter on computers).
    final hoverCursor = PointerStyle.cursorFor(settings.cursorHover);
    PointerStyle.hover = hoverCursor;
    final glow = colors.gold.withValues(alpha: PointerStyle.glowAlpha(settings.hoverGlow));
    final buttonCursor = WidgetStateProperty.all<MouseCursor>(hoverCursor);

    return MaterialApp(
      builder: (context, child) => Theme(
        // Every SnackBar in the app gets the compact bottom-left toast look.
        data: Theme.of(context).copyWith(
          snackBarTheme: AppToast.theme(MediaQuery.of(context).size.width, colors.gold),
        ),
        child: MouseRegion(
          cursor: PointerStyle.cursorFor(settings.cursorIdle),
          child: ValueListenableBuilder<bool>(
            valueListenable: DesktopManager.instance.miniMode,
            // The app stays alive underneath, so nothing is lost.
            builder: (context, mini, app) => Stack(fit: StackFit.expand, children: [
              // Keys must not reach the hidden app behind the small window, and
              // it keeps its normal minimum size so nothing in it overflows.
              OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: mini ? 480 : null,
                maxWidth: mini ? 480 : null,
                minHeight: mini ? 560 : null,
                maxHeight: mini ? 560 : null,
                child: Offstage(offstage: mini, child: ExcludeFocus(excluding: mini, child: app!)),
              ),
              if (mini)
                Positioned.fill(
                  child: MiniNext(
                    onClose: DesktopManager.instance.closeMini,
                    onOpenApp: () {
                      context.read<NavigationNotifier>().goToToday();
                      DesktopManager.instance.closeMini(keepOpen: true);
                    },
                    onPlan: () async {
                      context.read<NavigationNotifier>().goToToday();
                      await DesktopManager.instance.closeMini(keepOpen: true);
                      final sheet = GlobalErrorHandler.navigatorKey.currentContext;
                      if (sheet != null && sheet.mounted) unawaited(showPlanMyDay(sheet));
                    },
                  ),
                ),
            ]),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
      title: 'ThoughtHolder',
      navigatorKey: GlobalErrorHandler.navigatorKey,
      scaffoldMessengerKey: GlobalErrorHandler.messengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: colors.brightness,
        primaryColor: colors.gold,
        scaffoldBackgroundColor: colors.bg,
        cardColor: colors.card,
        dividerColor: colors.line,
        hoverColor: glow,
        textButtonTheme: TextButtonThemeData(style: ButtonStyle(mouseCursor: buttonCursor)),
        elevatedButtonTheme: ElevatedButtonThemeData(style: ButtonStyle(mouseCursor: buttonCursor)),
        filledButtonTheme: FilledButtonThemeData(style: ButtonStyle(mouseCursor: buttonCursor)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: ButtonStyle(mouseCursor: buttonCursor)),
        iconButtonTheme: IconButtonThemeData(style: ButtonStyle(mouseCursor: buttonCursor)),
        colorScheme: ColorScheme(
          brightness: colors.brightness,
          primary: colors.gold,
          onPrimary: Colors.black,
          secondary: colors.gold,
          onSecondary: Colors.black,
          error: colors.bad,
          onError: Colors.white,
          surface: colors.card,
          onSurface: colors.text,
        ),
        textTheme: GoogleFonts.atkinsonHyperlegibleTextTheme(
          ThemeData(brightness: colors.brightness).textTheme,
        ).apply(
          bodyColor: colors.text,
          displayColor: colors.text,
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Check for any recovered unfinished recordings
      context.read<BackgroundRecordingService>().checkUnfinishedRecording();

      // Connect notification service dependencies and settings to ThoughtProvider
      final nav = context.read<NavigationNotifier>();
      final provider = context.read<ThoughtProvider>();
      final settings = context.read<SettingsService>();
      provider.updateSettings(settings);
      nav.setLabsEnabled(settings.labsEnabled);
      settings.addListener(() => nav.setLabsEnabled(settings.labsEnabled));

      context.read<NotificationService>().updateDependencies(
            navigation: nav,
            provider: provider,
            settings: settings,
          );
      settings.recordAppActiveTime();

      // First run: a few questions that end with something to do. Each one
      // can be skipped. The app tour stays in Settings.
      final firstRun = !settings.hasSeenWelcomeTour;
      if (firstRun && mounted) {
        await settings.setHasSeenWelcomeTour(true);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DirectionScreen()),
        );
        if (!mounted) return;
      }

      // UPDATE 6 - Section B & D: Starter buckets for new users & migration
      if (!settings.hasChosenStarterBuckets) {
        if (provider.buckets.isNotEmpty || provider.thoughts.isNotEmpty) {
          // Existing user with data: migrate without showing the screen
          await settings.setHasChosenStarterBuckets(true);
        } else {
          // Fresh user: Show "Pick your starter buckets" screen once
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StarterBucketsScreen()),
            );
          }
        }
      }

      await _maybeOfferRawDefaultRecovery(provider, settings);

      // Today is cleared each day; new arrivals on Main count for today.
      // Loaded first, so an empty Main really is empty.
      await provider.loadThoughts();
      void countSorted() => unawaited(settings.noteUnsorted(
            {for (final t in provider.thoughts.where(provider.isUnsorted)) '${t['id']}'},
            {for (final t in provider.thoughts) '${t['id']}'},
          ));
      countSorted();
      provider.addListener(countSorted);
      await settings.noteMain(provider.mainThoughts);
      provider.addListener(() => unawaited(settings.noteMain(provider.mainThoughts)));

      // Now and then, ask about goals.
      Future<void> askAboutGoals() async {
        final navigator = GlobalErrorHandler.navigatorKey.currentState;
        final ctx = GlobalErrorHandler.navigatorKey.currentContext;
        if (!mounted || navigator == null || ctx == null || navigator.canPop()) return;
        await offerGoalQuestions(ctx, provider, settings);
      }

      Future.delayed(const Duration(seconds: 4), () {
        final mini = DesktopManager.instance.miniMode;
        if (!mini.value) {
          unawaited(askAboutGoals());
          return;
        }
        // The small window hides dialogs, so ask once it is closed.
        void onFull() {
          if (mini.value) return;
          mini.removeListener(onFull);
          unawaited(askAboutGoals());
        }

        mini.addListener(onFull);
      });

      // Goal steps and put-off tasks wait on the Board.
      void fill() => unawaited(fillBoard(provider, settings));
      fill();
      provider.addListener(fill);
      settings.addListener(fill);

      // Windows companion: opt-in daily briefing/check-in + lost hotkey nudge.
      if (DesktopManager.isDesktop) {
        DesktopManager.instance.onLostHotKey = () {
          WindowsCompanionService.instance.showLostNudge(provider, settings);
        };
        await WindowsCompanionService.instance.init();
        await WindowsCompanionService.instance.maybeShowDailyNudges(settings, provider);
        final anything = provider.thoughts.isNotEmpty;
        if (!firstRun && settings.popupNext && anything) await DesktopManager.instance.showMini();
      }

      // Startup self-check: fast, non-blocking, completely silent when everything is fine
      Future.delayed(const Duration(milliseconds: 300), () async {
        if (!mounted) return;
        try {
          final report = await SelfCheckService.instance.runSelfCheck();
          if (report.hasIssues && mounted) {
            final critical = report.overallStatus == CheckStatus.red;
            final issue = report.items.firstWhere(
              (i) => i.status == CheckStatus.red,
              orElse: () => report.items.firstWhere(
                (i) => i.status == CheckStatus.amber,
                orElse: () => report.items.first,
              ),
            );

            GlobalErrorHandler.messengerKey.currentState?.showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 8),
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.only(bottom: 80, left: 16, right: 94),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      issue.summary,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    const Text('Your ideas are completely safe.'),
                  ],
                ),
                action: SnackBarAction(
                  label: critical ? 'Restore' : 'Fix it',
                  textColor: const Color(0xFFFFD54F),
                  onPressed: () async {
                    if (critical) {
                      if (!mounted) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DiagnosticsScreen()),
                      );
                    } else {
                      final res = await SelfCheckService.instance.performSafeSelfRepair();
                      GlobalErrorHandler.messengerKey.currentState?.showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          behavior: SnackBarBehavior.floating,
                          margin: const EdgeInsets.only(bottom: 96, left: 16, right: 16),
                        ),
                      );
                    }
                  },
                ),
              ),
            );
          }
        } catch (_) {}
      });

      Future.delayed(const Duration(seconds: 2), () async {
        if (!mounted) return;
        final updateMsg = await AppUpdateService.instance.checkPostUpdateOutcome(settings);
        if (updateMsg != null && mounted) {
          GlobalErrorHandler.messengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(updateMsg),
              behavior: SnackBarBehavior.floating,
              action: updateMsg.startsWith('Update did not install')
                  ? SnackBarAction(
                      label: 'Open log',
                      onPressed: () {
                        Process.start('explorer.exe', ['/select,${AppUpdateService.instance.windowsUpdateLogPath}']);
                      },
                    )
                  : null,
            ),
          );
        }
      });

      // Look for updates on launch, whenever the app comes back to the front,
      // and every few hours while it stays open. A new version shows its prompt
      // by itself; nobody has to go and check.
      Future.delayed(const Duration(seconds: 2), _checkAndPromptForUpdate);
      _updateTimer?.cancel();
      _updateTimer = Timer.periodic(const Duration(hours: 3), (_) => _checkAndPromptForUpdate());
    });

    if (!kIsWeb && Platform.isAndroid) {
      // Cold start: app was launched by tapping the widget
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
      // Warm start: app already open/backgrounded
      HomeWidget.widgetClicked.listen(_handleWidgetUri);
    }
  }

  Timer? _updateTimer;
  bool _updateSheetOpen = false;
  String? _lastPromptedBuild;

  /// Checks for a new version (the service rate-limits itself) and, if there is
  /// one, shows the update prompt. Safe to call often.
  Future<void> _checkAndPromptForUpdate() async {
    if (!mounted || _updateSheetOpen) return;
    final settings = context.read<SettingsService>();
    final recService = context.read<BackgroundRecordingService>();
    if (AppUpdateService.instance.isVoiceCaptureActive(recService)) return;

    try {
      final manifest = await AppUpdateService.instance.checkForUpdates(
        settings: settings,
        manual: false,
      );
      if (manifest != null && mounted) {
        final isAvail = await AppUpdateService.instance.isUpdateAvailable(
          manifest: manifest,
          settings: settings,
        );
        if (isAvail && mounted && !_updateSheetOpen && _lastPromptedBuild != '${manifest.version}/${manifest.build}') {
        _lastPromptedBuild = '${manifest.version}/${manifest.build}';
          final isReq = await AppUpdateService.instance.isUpdateRequired(manifest);
          final installed = await AppUpdateService.instance.getInstalledVersion();
          if (mounted) {
            _updateSheetOpen = true;
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              isDismissible: !isReq,
              enableDrag: !isReq,
              backgroundColor: Colors.transparent,
              builder: (sheetCtx) => UpdateAvailableSheet(
                manifest: manifest,
                installedVersion: installed.versionName,
                isRequired: isReq,
                onStartUpdate: () {
                  Navigator.of(sheetCtx).pop();
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    isDismissible: false,
                    enableDrag: false,
                    backgroundColor: Colors.transparent,
                    builder: (modalCtx) => UpdatingModal(
                      manifest: manifest,
                      onRetry: () {
                        AppUpdateService.instance.startUpdate(
                          manifest: manifest,
                          settings: settings,
                          recordingService: recService,
                        );
                      },
                      onCancel: () {
                        AppUpdateService.instance.cancelUpdate();
                        Navigator.of(modalCtx).pop();
                      },
                    ),
                  );

                  AppUpdateService.instance.startUpdate(
                    manifest: manifest,
                    settings: settings,
                    recordingService: recService,
                  );
                },
              ),
            ).whenComplete(() => _updateSheetOpen = false);
          }
        }
      }
    } catch (_) {}
  }

  double _liveMainPage = 0.0;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<SettingsService>().recordAppActiveTime();
      context.read<NotificationService>().replanSoon();
      _checkAndPromptForUpdate();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      context.read<NotificationService>().onAppBackgrounded();
    }
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleWidgetUri(Uri? uri) {
    // initiallyLaunchedFromHomeWidget completes with null on a normal launch, so
    // only jump to Capture when the app was really opened from the widget.
    // Every widget entry point opens Capture idle; it never starts recording.
    if (uri == null) return;
    // The widget has three doors: Capture, the next step, and games.
    context.read<NotificationService>().handleRoute(uri.toString());
  }

  Future<void> _maybeOfferRawDefaultRecovery(
    ThoughtProvider provider,
    SettingsService settings,
  ) async {
    if (!mounted || settings.hasOfferedRawDefaultRecovery) return;
    final cutoff = DateTime.utc(2026, 11, 23, 1, 24, 31).millisecondsSinceEpoch;
    final candidates =
        await provider.fetchRawDefaultRecoveryCandidates(cutoff);
    await settings.setHasOfferedRawDefaultRecovery(true);
    if (!mounted || candidates.isEmpty) return;

    final count = candidates.length;
    final selectedIds = <String>{...candidates.map((e) => e['id'].toString())};
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Move recent Raw items back to Unsorted?'),
          content: SizedBox(
            width: 560,
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count recent thought${count == 1 ? '' : 's'} landed in Raw because Raw was the default capture bucket. '
                  'Untick any you filed in Raw on purpose. Done items are excluded.',
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.builder(
                    itemCount: candidates.length,
                    itemBuilder: (_, i) {
                      final t = candidates[i];
                      final id = t['id'].toString();
                      final raw = (t['content'] ?? t['title'] ?? '').toString().trim();
                      final text = raw.isEmpty ? '(untitled)' : raw;
                      final checked = selectedIds.contains(id);
                      return CheckboxListTile(
                        value: checked,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          text.length > 110 ? '${text.substring(0, 110)}...' : text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onChanged: (v) {
                          setDialogState(() {
                            if (v == true) {
                              selectedIds.add(id);
                            } else {
                              selectedIds.remove(id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A backup will be created before moving. Raw remains a normal bucket.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep in Raw'),
            ),
            FilledButton(
              onPressed: selectedIds.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text('Move ${selectedIds.length} to Unsorted'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await BackupService.instance.createBackup(
        customFileName:
            'pre_raw_recovery_${DateTime.now().millisecondsSinceEpoch}.db',
      );
      final moved = await provider.moveRawThoughtsToUnsorted(selectedIds.toList());
      if (!mounted) return;
      GlobalErrorHandler.messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('Moved $moved item${moved == 1 ? '' : 's'} to Unsorted. Backup created.')),
      );
    } catch (e) {
      if (!mounted) return;
      GlobalErrorHandler.messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('Could not move Raw items: $e')),
      );
    }
  }

  static const List<String> _tabTitles = ['TODAY', 'CAPTURE', 'LIBRARY'];
  static const List<String> _tabTitlesLabs = ['TODAY', 'CAPTURE', 'LIBRARY', 'GAMES'];

  BottomNavigationBarItem _tabItem(String label, int index, IconData icon, IconData activeIcon, int liveIndex) {
    return BottomNavigationBarItem(
      label: label,
      icon: Semantics(
        label: '$label, tab ${index + 1} of 4${liveIndex == index ? ', selected' : ''}',
        child: Icon(icon, size: 26),
      ),
      activeIcon: Semantics(
        label: '$label, tab ${index + 1} of 4, selected',
        child: Icon(activeIcon, size: 26),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavigationNotifier>();
    final settings = context.watch<SettingsService>();
    final bgRecording = context.watch<BackgroundRecordingService>();
    final colors = AppColors.of(settings.theme);
    final currentIndex = nav.mainTabIndex;
    final bool inLibrary = currentIndex == NavigationNotifier.tabLibrary;
    final bool isBucketOpen = (inLibrary && nav.streamSubTab == 'sorted' && nav.selectedBucket != null);
    final bool isBoardFullscreen = (inLibrary && nav.isBoardExpanded && !nav.isTrashOpen && nav.selectedBucket == null);

    final labs = settings.labsEnabled && nav.labsEnabled;
    final tabCount = labs ? 4 : 3;
    final titles = labs ? _tabTitlesLabs : _tabTitles;
    final clampedIndex = currentIndex >= tabCount ? (tabCount - 1) : currentIndex;
    final liveIndex = _liveMainPage.round().clamp(0, tabCount - 1);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f1): () => HelpSheet.showForCurrentPlace(context, colors),
        const SingleActivator(LogicalKeyboardKey.pageDown, control: true): () {
          if (nav.mainTabIndex < (labs ? NavigationNotifier.tabGames : NavigationNotifier.tabLibrary)) {
            nav.setMainTab(nav.mainTabIndex + 1);
          }
        },
        const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () {
          if (nav.mainTabIndex > NavigationNotifier.tabToday) {
            nav.setMainTab(nav.mainTabIndex - 1);
          }
        },
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (nav.selectedBucket != null) {
            nav.selectBucket(null);
            return;
          }
          if (nav.isTrashOpen) {
            nav.closeTrash();
            return;
          }
          if (nav.isBoardExpanded) {
            nav.setBoardExpanded(false);
            return;
          }
          if (nav.mainTabIndex != NavigationNotifier.tabToday) {
            nav.goToToday();
            return;
          }
          if (!kIsWeb && Platform.isAndroid) {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: colors.bg,
          appBar: isBoardFullscreen
              ? null
              : AppBar(
                  automaticallyImplyLeading: false,
                  title: Text(
                    titles[clampedIndex.clamp(0, tabCount - 1)],
                    style: TextStyle(
                      color: colors.gold,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                      fontSize: 17,
                    ),
                  ),
                  centerTitle: true,
                  backgroundColor: colors.bg,
                  elevation: 0,
                  actions: [
                    IconButton(
                      icon: Icon(Icons.help_outline, color: colors.gold),
                      tooltip: 'Help: I am lost or looking for something (F1)',
                      onPressed: () => HelpSheet.showForCurrentPlace(context, colors),
                    ),
                    IconButton(
                      icon: Icon(Icons.settings_outlined, color: colors.mute),
                      tooltip: 'Settings: connect Groq',
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const SettingsModal(),
                        );
                      },
                    ),
                  ],
                ),
          body: Stack(children: [
            Positioned.fill(child: SwipeTabs(
            currentIndex: clampedIndex,
            tabLabels: labs ? const ['Today', 'Capture', 'Library', 'Games'] : const ['Today', 'Capture', 'Library'],
            enabled: settings.swipeCaptureStream &&
                !isBucketOpen &&
                !nav.isTrashOpen &&
                !bgRecording.isRecording &&
                MediaQuery.viewInsetsOf(context).bottom == 0,
            thresholdFraction: settings.swipeThresholdFraction,
            isRecording: bgRecording.isRecording,
            onDragProgress: (page) {
              if ((page - _liveMainPage).abs() > 0.05) {
                setState(() => _liveMainPage = page);
              }
            },
            onTabChanged: (index) {
              setState(() => _liveMainPage = index.toDouble());
              nav.setMainTab(index);
            },
            children: labs
                ? const [TodayScreen(), CaptureScreen(), LibraryScreen(), GamesMenuScreen()]
                : const [TodayScreen(), CaptureScreen(), LibraryScreen()],
          )),
            // The full-screen Board has no top bar, so give help its own small button.
            if (isBoardFullscreen)
              Positioned(
                right: 10,
                top: 10,
                child: SafeArea(
                  child: Material(
                    color: colors.card.withValues(alpha: .92),
                    shape: CircleBorder(side: BorderSide(color: colors.gold.withValues(alpha: .6))),
                    child: IconButton(
                      icon: Icon(Icons.help_outline, color: colors.gold),
                      tooltip: 'Help: I am lost or looking for something (F1)',
                      onPressed: () => HelpSheet.showForCurrentPlace(context, colors),
                    ),
                  ),
                ),
              ),
          ]),
          bottomNavigationBar: isBucketOpen
              ? null
              : Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: colors.line, width: 2)),
                  ),
                  child: BottomNavigationBar(
              currentIndex: liveIndex,
              onTap: (index) {
                setState(() => _liveMainPage = index.toDouble());
                context.read<NavigationNotifier>().setMainTab(index);
              },
              type: BottomNavigationBarType.fixed,
              backgroundColor: colors.card,
              selectedItemColor: colors.gold,
              unselectedItemColor: colors.mute,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              items: [
                _tabItem('Today', 0, Icons.today_outlined, Icons.today, liveIndex),
                _tabItem('Capture', 1, Icons.mic_outlined, Icons.mic, liveIndex),
                _tabItem('Library', 2, Icons.dashboard_outlined, Icons.dashboard, liveIndex),
                if (labs)
                  _tabItem('Games', 3, Icons.sports_esports_outlined, Icons.sports_esports, liveIndex),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
