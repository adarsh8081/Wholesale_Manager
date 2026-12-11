import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholesale_manager/app.dart';
import 'package:wholesale_manager/core/db/app_database.dart';
import 'package:wholesale_manager/features/billing/data/billing_service.dart';
import 'package:wholesale_manager/features/customers/data/customer_repository.dart';
import 'package:wholesale_manager/features/customers/domain/customer_models.dart';
import 'package:wholesale_manager/features/products/data/product_repository.dart';
import 'package:wholesale_manager/features/settings/data/settings_repository.dart';
import 'package:wholesale_manager/features/settings/domain/app_settings_model.dart';

List<Override> _baseOverrides({BusinessSettings? settings}) {
  return [
    businessSettingsProvider.overrideWithValue(
      AsyncData(settings ?? const BusinessSettings()),
    ),
    billsListProvider.overrideWithValue(const AsyncData(<Bill>[])),
    customerSummariesProvider.overrideWithValue(
      const AsyncData(<CustomerSummary>[]),
    ),
    activeProductsProvider.overrideWithValue(const AsyncData(<Product>[])),
  ];
}

void main() {
  testWidgets('renders bottom nav tabs and switches views', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [..._baseOverrides()],
        child: const WholesaleManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('New Bill'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    expect(find.text('No products yet — tap + to add'), findsOneWidget);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Backup & Restore'), findsOneWidget);
  });

  testWidgets('renders Hindi localized navigation labels when language is hi', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ..._baseOverrides(settings: const BusinessSettings(language: 'hi')),
        ],
        child: const WholesaleManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('होम'), findsOneWidget);
    expect(find.text('नया बिल'), findsOneWidget);
    expect(find.text('ग्राहक'), findsOneWidget);
    expect(find.text('स्टॉक'), findsOneWidget);
    expect(find.text('और'), findsOneWidget);
  });

  testWidgets('PinLockGate blocks access until valid 4-digit PIN is entered', (
    tester,
  ) async {
    const salt = 'test_salt';
    final hash = SettingsRepository.hashPin('1234', salt);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ..._baseOverrides(
            settings: BusinessSettings(pinHash: hash, pinSalt: salt),
          ),
        ],
        child: const WholesaleManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enter PIN'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect PIN'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('New Bill screen calculates live totals from searched product', (
    tester,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final sampleProduct = Product(
      id: 1,
      name: 'Almonds Loose',
      brand: 'Local',
      category: 'Dry Fruits',
      unit: 'kg',
      packSizeMilli: 1000,
      hsn: '',
      gstRateBp: 0,
      purchasePricePaise: 60000,
      sellingPricePaise: 25000,
      mrpPaise: 30000,
      stockMilli: 10000,
      reorderLevelMilli: 2000,
      isActive: 1,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          businessSettingsProvider.overrideWithValue(
            const AsyncData(BusinessSettings()),
          ),
          billsListProvider.overrideWithValue(const AsyncData(<Bill>[])),
          customerSummariesProvider.overrideWithValue(
            const AsyncData(<CustomerSummary>[]),
          ),
          activeProductsProvider.overrideWithValue(AsyncData([sampleProduct])),
        ],
        child: const WholesaleManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New Bill'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Search products or brand'),
      'Almonds',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Almonds Loose'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Qty (kg)'), '1.5');
    await tester.pumpAndSettle();

    expect(find.text('₹375'), findsWidgets);
  });
}
