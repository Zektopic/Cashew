import 'dart:convert';

import 'package:budget/struct/cloudBackupPassphrase.dart';
import 'package:budget/struct/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _channel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void _breakSecureStorage() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (_) async {
    throw PlatformException(code: 'keystore');
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> stored = {};

  setUp(() {
    stored.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (MethodCall call) async {
      final String key = call.arguments['key'];
      if (call.method == 'write') stored[key] = call.arguments['value'];
      if (call.method == 'delete') stored.remove(key);
      return call.method == 'read' ? stored[key] : null;
    });
    appStateSettings = {
      "encryptCloudBackups": true,
      legacyCloudBackupPassphraseSetting: "",
    };
  });

  test('is null only when encryption is off', () async {
    appStateSettings["encryptCloudBackups"] = false;
    await saveCloudBackupPassphrase("secret");
    expect(await getCloudBackupPassphrase(), isNull);
  });

  test('throws, never null, when encryption is on without a passphrase',
      () async {
    await expectLater(getCloudBackupPassphrase(), throwsA(isA<String>()));
    _breakSecureStorage();
    await expectLater(getCloudBackupPassphrase(), throwsA(isA<String>()));
  });

  test('migration moves the passphrase and clears the plain text', () async {
    appStateSettings[legacyCloudBackupPassphraseSetting] = "secret";
    expect(await migrateCloudBackupPassphrase(), isTrue);
    expect(appStateSettings[legacyCloudBackupPassphraseSetting], "");
    expect(await getCloudBackupPassphrase(), "secret");
    expect(await migrateCloudBackupPassphrase(), isFalse);
  });

  test('a failed migration keeps the passphrase working', () async {
    appStateSettings[legacyCloudBackupPassphraseSetting] = "secret";
    _breakSecureStorage();
    expect(await migrateCloudBackupPassphrase(), isFalse);
    expect(appStateSettings[legacyCloudBackupPassphraseSetting], "secret");
    expect(await getCloudBackupPassphrase(), "secret");
  });

  test('restoring an old backup keeps the passphrase of this device', () async {
    await saveCloudBackupPassphrase("current");
    appStateSettings[legacyCloudBackupPassphraseSetting] = "old";
    expect(await migrateCloudBackupPassphrase(), isTrue);
    expect(await getCloudBackupPassphrase(), "current");
  });

  test('saving reports storage that silently drops the value', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (_) async => null);
    await expectLater(
        saveCloudBackupPassphrase("secret"), throwsA(isA<String>()));
  });

  test('reset deletes the passphrase', () async {
    await saveCloudBackupPassphrase("secret");
    await deleteCloudBackupPassphrase();
    expect(stored, isEmpty);
  });

  test('the settings copy inside backups never contains the passphrase', () {
    final String result = removeSecretsFromSettingsJSON(json.encode({
      legacyCloudBackupPassphraseSetting: "secret",
      "theme": "dark",
    }));
    expect(result, isNot(contains("secret")));
    expect(json.decode(result)["theme"], "dark");
  });
}
