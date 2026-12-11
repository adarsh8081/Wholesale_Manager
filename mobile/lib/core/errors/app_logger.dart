import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../db/app_database.dart';

/// Persists unexpected runtime errors into the local `error_log` table.
class AppLogger {
  AppLogger(this._db);

  final AppDatabase _db;

  Future<void> logError(String area, Object error, [StackTrace? stack]) async {
    try {
      await _db
          .into(_db.errorLog)
          .insert(
            ErrorLogCompanion.insert(
              at: DateTime.now().toUtc().millisecondsSinceEpoch,
              area: Value(area),
              message: Value(error.toString()),
              stack: Value(stack?.toString()),
            ),
          );
    } catch (e) {
      debugPrint('AppLogger failed ($area): $e');
    }
  }
}
