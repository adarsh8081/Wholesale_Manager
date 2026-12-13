import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/alerts/presentation/alerts_screen.dart';
import 'features/auth/presentation/auth_gate_screen.dart';
import 'features/auth/presentation/profile_screen.dart';
import 'features/backup/presentation/backup_screen.dart';
import 'features/billing/presentation/bill_detail_screen.dart';
import 'features/billing/presentation/bills_screen.dart';
import 'features/billing/presentation/new_bill_screen.dart';
import 'features/customers/presentation/customer_detail_screen.dart';
import 'features/customers/presentation/customers_screen.dart';
import 'features/diagnostics/presentation/diagnostics_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/products/presentation/product_detail_screen.dart';
import 'features/products/presentation/stock_screen.dart';
import 'features/purchases/presentation/new_purchase_screen.dart';
import 'features/purchases/presentation/purchases_screen.dart';
import 'features/purchases/presentation/suppliers_screen.dart';
import 'features/reports/presentation/reports_screen.dart';
import 'features/scanner/presentation/scan_hub_screen.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/presentation/more_screen.dart';
import 'features/settings/presentation/pin_lock_gate.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/storage/presentation/local_vault_screen.dart';
import 'l10n/app_localizations.dart';

CustomTransitionPage<void> _fadeSlidePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 240),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, widget) {
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(position: slide, child: widget),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/new-bill',
                builder: (context, state) => const NewBillScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customers',
                builder: (context, state) => const CustomersScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => CustomerDetailScreen(
                      customerId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/stock',
                builder: (context, state) => const StockScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => ProductDetailScreen(
                      productId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const MoreScreen(),
                routes: [
                  GoRoute(
                    path: 'bills',
                    builder: (context, state) => const BillsScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => BillDetailScreen(
                          billId: int.parse(state.pathParameters['id']!),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'purchases',
                    builder: (context, state) => const PurchasesScreen(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => const NewPurchaseScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'suppliers',
                    builder: (context, state) => const SuppliersScreen(),
                  ),
                  GoRoute(
                    path: 'reports',
                    builder: (context, state) => const ReportsScreen(),
                  ),
                  GoRoute(
                    path: 'alerts',
                    builder: (context, state) => const AlertsScreen(),
                  ),
                  GoRoute(
                    path: 'backup',
                    builder: (context, state) => const BackupScreen(),
                  ),
                  GoRoute(
                    path: 'diagnostics',
                    builder: (context, state) => const DiagnosticsScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (context, state) => const SettingsScreen(),
                  ),
                  GoRoute(
                    path: 'profile',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const ProfileScreen()),
                  ),
                  GoRoute(
                    path: 'vault',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const LocalVaultScreen()),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/scan',
        pageBuilder: (context, state) {
          final tab =
              int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0;
          return _fadeSlidePage(state, ScanHubScreen(initialTab: tab));
        },
      ),
    ],
  );
});

class WholesaleManagerApp extends ConsumerWidget {
  const WholesaleManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final settingsAsync = ref.watch(businessSettingsProvider);
    final settings = settingsAsync.asData?.value;
    final lang = settings?.language ?? 'en';

    return MaterialApp.router(
      title: 'Wholesale Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        if (settings != null && !settings.isLoggedIn) {
          return Overlay(
            initialEntries: [
              OverlayEntry(builder: (_) => const AuthGateScreen()),
            ],
          );
        }
        return PinLockGate(child: child ?? const SizedBox.shrink());
      },
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_box_outlined),
            selectedIcon: const Icon(Icons.add_box),
            label: l10n.navNewBill,
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people),
            label: l10n.navCustomers,
          ),
          NavigationDestination(
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: l10n.navStock,
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu),
            label: l10n.navMore,
          ),
        ],
      ),
    );
  }
}
