import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android release disables cleartext and enables R8 shrinking', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final gradle = File(
      'android/app/build.gradle.kts',
    ).readAsStringSync();

    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(manifest, contains('android:allowBackup="false"'));
    expect(gradle, contains('isMinifyEnabled = true'));
  });

  test('iOS App Transport Security disallows arbitrary loads', () {
    final plist = File(
      'ios/Runner/Info.plist',
    ).readAsStringSync();

    expect(plist, contains('<key>NSAppTransportSecurity</key>'));
    expect(plist, contains('<key>NSAllowsArbitraryLoads</key>'));
    expect(plist, contains('<false/>'));
  });

  test('Android release workflow uses Dart obfuscation symbols', () {
    final workflow = File(
      '.github/workflows/release-android.yml',
    ).readAsStringSync();

    expect(workflow, contains('--obfuscate'));
    expect(workflow, contains('--split-debug-info=build/symbols/android'));
  });
}
