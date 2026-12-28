import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/background_recording_service.dart';
import 'package:thought_holder_flutter/gamification_provider.dart';
import 'package:thought_holder_flutter/main.dart';
import 'package:thought_holder_flutter/navigation_service.dart';
import 'package:thought_holder_flutter/notification_service.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/sound_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> items;
  _Fake(this.items);
  @override
  List<Map<String, dynamic>> get thoughts => items;
  @override
  List<Map<String, dynamic>> get mainThoughts => items.where((t) => t['bucket'] == 'Main').toList();
  @override
  List<Map<String, dynamic>> get unsortedThoughts => items.where((t) => t['bucket'] == null).toList();
  @override
  int get unsortedCount => unsortedThoughts.length;
}

Map<String, dynamic> _t(String id, String text, {String? bucket}) => {
      'id': id,
      'thought_id': 'LOG-$id',
      'content': text,
      'title': text,
      'title_source': 'user',
      'bucket': bucket,
      'created_at': DateTime(2026, 1, 1).millisecondsSinceEpoch,
      'type': 'text',
      'status': 'active',
      'done': 0,
      'trashed': 0,
    };

/// Renders the real app shell with the same provider set main() uses and checks
/// that something visible actually appears (guards against a blank screen).
void main() {
  late Directory tempDir;
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => Directory.systemTemp.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('th_shell_');
    Hive.init(tempDir.path);
    settings = SettingsService();
    await settings.init();
    await settings.setHasSeenWelcomeTour(true); // the tour has its own test
  });

  tearDownAll(() async {
    // Hive.close() would wait on a write started inside the fake clock (the shell records
    // app-active time on startup) and never return, so just drop the temp dir.
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> pumpShell(WidgetTester tester, List<Map<String, dynamic>> items, {Size size = const Size(430, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: _Fake(items)),
        ChangeNotifierProvider(create: (_) => GamificationProvider()),
        ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
        ChangeNotifierProvider(create: (_) => NavigationNotifier()),
        ChangeNotifierProvider(create: (_) => BackgroundRecordingService()),
        ChangeNotifierProvider(create: (_) => NotificationService()),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<SoundService>.value(value: SoundService.instance),
      ],
      child: const MaterialApp(home: MainShell()),
    ));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('shell shows Today with three tabs, Games hidden (not a blank screen)', (tester) async {
    await pumpShell(tester, [_t('1', 'Write report', bucket: 'Main'), _t('2', 'loose idea')]);
    expect(tester.takeException(), isNull);
    expect(find.text('Today'), findsWidgets); // bottom tab
    expect(find.text('Capture'), findsWidgets);
    expect(find.text('Library'), findsWidgets);
    expect(find.text('Games'), findsNothing); // hidden until Labs is on
    expect(find.text('Write report'), findsWidgets); // the Main task is visible on Today
  });

  testWidgets('shell with no data still shows something useful', (tester) async {
    await pumpShell(tester, const []);
    expect(tester.takeException(), isNull);
    expect(find.text('Nothing planned yet'), findsOneWidget);
  });
}
