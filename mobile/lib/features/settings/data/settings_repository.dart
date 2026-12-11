import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../domain/app_settings_model.dart';

class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Stream<BusinessSettings> watchSettings() {
    return _db.select(_db.appSettings).watch().map((rows) {
      final map = {for (final r in rows) r.key: r.value};
      return BusinessSettings.fromMap(map);
    });
  }

  Future<BusinessSettings> getSettings() async {
    final rows = await _db.select(_db.appSettings).get();
    return BusinessSettings.fromMap({for (final r in rows) r.key: r.value});
  }

  Future<void> saveSettings(BusinessSettings settings) async {
    final map = settings.toMap();
    await _db.batch((b) {
      b.insertAllOnConflictUpdate(
        _db.appSettings,
        map.entries
            .map((e) => AppSettingsCompanion.insert(key: e.key, value: e.value))
            .toList(),
      );
    });
  }

  Future<void> updateKey(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> setPin(String pin) async {
    final rng = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final salt = base64UrlEncode(saltBytes);
    final hash = hashPin(pin, salt);
    await _db.transaction(() async {
      await updateKey('pin_salt', salt);
      await updateKey('pin_hash', hash);
    });
  }

  Future<void> clearPin() async {
    await _db.transaction(() async {
      await updateKey('pin_salt', '');
      await updateKey('pin_hash', '');
    });
  }

  static String hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  bool verifyPin(BusinessSettings settings, String pin) {
    if (!settings.hasPin) return true;
    return hashPin(pin, settings.pinSalt) == settings.pinHash;
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(appDatabaseProvider));
});

final businessSettingsProvider = StreamProvider<BusinessSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});
