import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/config/update_config.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/widgets/update_sheets.dart';

VersionManifest _manifest(int notes) => VersionManifest.fromJson({
      'version': '9.9.9',
      'build': 999,
      'minSupportedBuild': 1,
      'notes': [for (var i = 0; i < notes; i++) 'A fairly long release note number $i that wraps over a couple of lines on a phone screen'],
    });

void main() {
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_upd_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Hive.init(dir.path);
    settings = SettingsService();
    await settings.init();
  });

  testWidgets('a very long What\'s New still shows the Update button and scrolls', (tester) async {
    tester.view.physicalSize = const Size(400, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<SettingsService>.value(
      value: settings,
      child: MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: UpdateAvailableSheet(manifest: _manifest(40), installedVersion: '1.0.0', isRequired: false, onStartUpdate: () {}),
          ),
        ),
      ),
    ));
    await tester.pump();

    final button = tester.getRect(find.text('Update now'));
    expect(button.bottom <= 640 && button.top >= 0, isTrue, reason: 'Update now must be on screen');

    // The notes list scrolls: the last note is off screen until we scroll.
    expect(tester.getRect(find.textContaining('number 39')).top > 640, isTrue, reason: 'last note starts off screen');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -6000));
    await tester.pump();
    final last = tester.getRect(find.textContaining('number 39'));
    expect(last.top >= 0 && last.bottom <= 640, isTrue, reason: 'after scrolling the last note is visible');
    expect(tester.getRect(find.text('Update now')).bottom <= 640, isTrue);
  });
}
