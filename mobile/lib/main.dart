import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/db/database_provider.dart';
import 'features/alerts/data/alert_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();

  if (!kIsWeb) {
    unawaited(NotificationHelper.scheduleDailyBackgroundSummary());
  }

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    container
        .read(appLoggerProvider)
        .logError('flutter_error', details.exception, details.stack);
  };

  runZonedGuarded(
    () {
      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const WholesaleManagerApp(),
        ),
      );
    },
    (error, stack) {
      container.read(appLoggerProvider).logError('zone_error', error, stack);
    },
  );
}
