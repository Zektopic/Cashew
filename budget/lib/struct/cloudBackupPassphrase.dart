import 'package:budget/struct/settings.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const String _storageKey = "cloudBackupPassphrase";

/// Settings key that held the passphrase in plain text up to 5.5.0. Only read
/// to migrate it, and as a fallback if this device's secure storage is broken.
const String legacyCloudBackupPassphraseSetting = "cloudBackupPassword";

// A desktop keyring can wait on a system prompt; never hang the app on it.
const Duration _timeout = Duration(seconds: 10);

/// Replaced in tests.
FlutterSecureStorage cloudBackupSecureStorage = const FlutterSecureStorage();

String? _legacyPassphrase() {
  final dynamic legacy = appStateSettings[legacyCloudBackupPassphraseSetting];
  return legacy is String && legacy.isNotEmpty ? legacy : null;
}

Future<String?> _readSecure() async {
  final String? stored =
      await cloudBackupSecureStorage.read(key: _storageKey).timeout(_timeout);
  return stored == null || stored.isEmpty ? null : stored;
}

/// Stores [passphrase] in the platform's secure storage and reads it back.
/// Throws if it could not be stored, so callers never enable encryption with a
/// passphrase that is already lost.
Future<void> saveCloudBackupPassphrase(String passphrase) async {
  await cloudBackupSecureStorage
      .write(key: _storageKey, value: passphrase)
      .timeout(_timeout);
  if (await _readSecure() != passphrase) {
    throw ("The passphrase could not be saved in this device's secure storage");
  }
}

/// Forgets the passphrase. Used when the app is reset.
Future<void> deleteCloudBackupPassphrase() async {
  try {
    await cloudBackupSecureStorage.delete(key: _storageKey).timeout(_timeout);
  } catch (e) {
    print("Could not delete the cloud backup passphrase: " + e.toString());
  }
}

/// The passphrase for backups uploaded to Google Drive, or null when cloud
/// backup encryption is off.
///
/// Throws when encryption is on but the passphrase is not available, for
/// example after restoring a backup on a new device. It must not return null in
/// that case: null means "upload unencrypted".
///
/// This protects the copy in Google Drive, and keeps the passphrase out of the
/// settings file and out of every exported database. It does not protect
/// against someone using the unlocked app, because automatic backups have to
/// run without asking. In browsers, secure storage is no stronger than the
/// browser profile itself.
Future<String?> getCloudBackupPassphrase() async {
  if (appStateSettings["encryptCloudBackups"] != true) return null;
  String? passphrase;
  try {
    passphrase = await _readSecure();
  } catch (e) {
    print("Could not read the cloud backup passphrase: " + e.toString());
  }
  passphrase ??= _legacyPassphrase();
  if (passphrase == null) {
    throw ("The cloud backup passphrase is missing on this device. Turn "
        "Encrypt Cloud Backups off and on again to enter it.");
  }
  return passphrase;
}

/// Moves a passphrase saved by an older version out of the settings.
///
/// The plain text copy is only cleared once secure storage returned the same
/// value. A passphrase that is already in secure storage wins, so restoring an
/// old backup does not replace the one this device uses.
///
/// Returns true if [appStateSettings] changed and has to be saved.
Future<bool> migrateCloudBackupPassphrase() async {
  final String? legacy = _legacyPassphrase();
  if (legacy == null) return false;
  try {
    if (await _readSecure() == null) await saveCloudBackupPassphrase(legacy);
  } catch (e) {
    print("Could not move the cloud backup passphrase: " + e.toString());
    return false;
  }
  appStateSettings[legacyCloudBackupPassphraseSetting] = "";
  return true;
}
