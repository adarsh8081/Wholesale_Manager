import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/db/app_database.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../customers/data/customer_repository.dart';
import '../../customers/domain/customer_models.dart';
import '../../products/data/product_repository.dart';

class AlertSnapshot {
  const AlertSnapshot({
    required this.lowStockProducts,
    required this.overdueCustomers,
    required this.totalOverduePaise,
  });

  final List<Product> lowStockProducts;
  final List<CustomerSummary> overdueCustomers;
  final int totalOverduePaise;

  int get totalCount => lowStockProducts.length + overdueCustomers.length;
}

class AlertService {
  const AlertService._();

  static AlertSnapshot compute({
    required List<Product> products,
    required List<CustomerSummary> customers,
  }) {
    final lowStock =
        products
            .where(
              (p) => p.isActive == 1 && p.stockMilli <= p.reorderLevelMilli,
            )
            .toList()
          ..sort((a, b) => a.stockMilli.compareTo(b.stockMilli));

    final overdue = customers.where((c) => c.overduePaise > 0).toList()
      ..sort((a, b) => b.overduePaise.compareTo(a.overduePaise));

    final totalOverdue = overdue.fold<int>(0, (sum, c) => sum + c.overduePaise);
    return AlertSnapshot(
      lowStockProducts: lowStock,
      overdueCustomers: overdue,
      totalOverduePaise: totalOverdue,
    );
  }
}

final alertSnapshotProvider = Provider<AsyncValue<AlertSnapshot>>((ref) {
  final productsAsync = ref.watch(activeProductsProvider);
  final customersAsync = ref.watch(customerSummariesProvider);
  return switch ((productsAsync, customersAsync)) {
    (AsyncData(value: final products), AsyncData(value: final customers)) =>
      AsyncData(AlertService.compute(products: products, customers: customers)),
    (AsyncError(:final error, :final stackTrace), _) => AsyncError(
      error,
      stackTrace,
    ),
    (_, AsyncError(:final error, :final stackTrace)) => AsyncError(
      error,
      stackTrace,
    ),
    _ => const AsyncLoading(),
  };
});

class NotificationHelper {
  NotificationHelper._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    const settings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  static Future<void> showSummaryNotification({
    required int lowStockCount,
    required int overdueCount,
    required int overduePaise,
  }) async {
    await initialize();
    const androidDetails = AndroidNotificationDetails(
      'wholesale_daily_summary',
      'Daily Business Alerts',
      channelDescription:
          'Daily summary of low stock and overdue customer balances',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );
    final body =
        '$lowStockCount low-stock items · $overdueCount overdue (${Money(overduePaise).format()})';
    await _plugin.show(
      id: 1001,
      title: 'Wholesale Manager · ${AppDates.formatDisplay(DateTime.now())}',
      body: body,
      notificationDetails: details,
    );
  }

  static Future<void> ensureNotificationPermission() async {
    if (Platform.isAndroid || Platform.isIOS) {
      await Permission.notification.request();
    }
  }

  static Future<void> scheduleDailyBackgroundSummary() async {
    if (!Platform.isAndroid) return;
    await Workmanager().initialize(dailyAlertCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      'wholesale_daily_alert_task',
      'wholesale_daily_alert',
      frequency: const Duration(hours: 24),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }
}

@pragma('vm:entry-point')
void dailyAlertCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final db = AppDatabase();
    try {
      final products = await (db.select(
        db.products,
      )..where((p) => p.isActive.equals(1))).get();
      final customers = await CustomerRepository(db)
          .watchCustomerSummaries()
          .first;
      final snapshot = AlertService.compute(
        products: products,
        customers: customers,
      );
      if (snapshot.totalCount > 0) {
        await NotificationHelper.showSummaryNotification(
          lowStockCount: snapshot.lowStockProducts.length,
          overdueCount: snapshot.overdueCustomers.length,
          overduePaise: snapshot.totalOverduePaise,
        );
      }
      return true;
    } finally {
      await db.close();
    }
  });
}
