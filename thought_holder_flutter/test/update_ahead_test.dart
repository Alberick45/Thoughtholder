import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:thought_holder_flutter/config/update_config.dart';
import 'package:thought_holder_flutter/services/app_update_service.dart';

VersionManifest _manifest(String version, int build) => VersionManifest(
      version: version,
      build: build,
      minSupportedBuild: 0,
      notes: const [],
      android: null,
      windows: null,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The installed app is a 9.9.2 test build (build 902), as in the real report.
  setUpAll(() {
    PackageInfo.setMockInitialValues(
      appName: 'ThoughtHolder',
      packageName: 'com.example.thoughtholder',
      version: '9.9.2',
      buildNumber: '902',
      buildSignature: '',
    );
  });

  test('a test build newer than the release is "ahead", not "up to date"', () async {
    expect(await AppUpdateService.instance.isAheadOfRelease(_manifest('1.6.1', 125)), isTrue);
  });

  test('being ahead means no update is offered', () async {
    // (the dialog, not the update sheet, is what the user should see)
    expect(await AppUpdateService.instance.isAheadOfRelease(_manifest('9.9.1', 901)), isTrue);
  });

  test('equal or older than the release is not "ahead"', () async {
    expect(await AppUpdateService.instance.isAheadOfRelease(_manifest('9.9.2', 902)), isFalse);
    expect(await AppUpdateService.instance.isAheadOfRelease(_manifest('9.9.3', 903)), isFalse);
    expect(await AppUpdateService.instance.isAheadOfRelease(_manifest('10.0.0', 1000)), isFalse);
  });

  test('semver compares numbers, not text (9.9.2 < 10.0.0, 1.10.0 > 1.9.0)', () {
    expect(AppUpdateService.compareSemVer('9.9.2', '10.0.0'), lessThan(0));
    expect(AppUpdateService.compareSemVer('1.10.0', '1.9.0'), greaterThan(0));
  });
}
