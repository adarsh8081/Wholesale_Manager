import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../errors/app_logger.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final appLoggerProvider = Provider<AppLogger>((ref) {
  return AppLogger(ref.watch(appDatabaseProvider));
});
