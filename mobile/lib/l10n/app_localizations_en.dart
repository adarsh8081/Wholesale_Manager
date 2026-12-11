// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Wholesale Manager';

  @override
  String get navHome => 'Home';

  @override
  String get navNewBill => 'New Bill';

  @override
  String get navCustomers => 'Customers';

  @override
  String get navStock => 'Stock';

  @override
  String get navMore => 'More';

  @override
  String get todaysSales => 'Today\'s Sales';

  @override
  String get thisMonthSales => 'This Month';

  @override
  String get totalPending => 'Total Pending';

  @override
  String get overdueAmount => 'Overdue';

  @override
  String get lowStockCount => 'Low Stock';

  @override
  String get addPayment => 'Record Payment';

  @override
  String get topOverdueCustomers => 'Top Overdue Customers';

  @override
  String get noOverdueCustomers => 'All caught up — no overdue balances';

  @override
  String get searchProductsHint => 'Search products or brand';

  @override
  String get searchCustomersHint => 'Search customer, shop, phone or area';

  @override
  String get searchBillsHint => 'Search bill no or customer';

  @override
  String get lowStockFilter => 'Low stock';

  @override
  String get overdueFilter => 'Overdue';

  @override
  String get allAreas => 'All areas';

  @override
  String get addProduct => 'Add Product';

  @override
  String get editProduct => 'Edit Product';

  @override
  String get addCustomer => 'Add Customer';

  @override
  String get editCustomer => 'Edit Customer';

  @override
  String get adjustStock => 'Adjust Stock';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Deactivate';

  @override
  String get confirm => 'Confirm';

  @override
  String get bills => 'Bills';

  @override
  String get purchases => 'Purchases';

  @override
  String get suppliers => 'Suppliers';

  @override
  String get reports => 'Reports';

  @override
  String get alerts => 'Alerts';

  @override
  String get settings => 'Settings';

  @override
  String get backupRestore => 'Backup & Restore';

  @override
  String get diagnostics => 'Diagnostics & Integrity';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get hindi => 'Hindi (हिन्दी)';

  @override
  String get emptyStockTitle => 'No products yet — tap + to add';

  @override
  String get emptyCustomersTitle => 'No customers yet — tap + to add';

  @override
  String get emptyBillsTitle => 'No bills yet — tap New Bill to create one';

  @override
  String get emptySuppliersTitle => 'No suppliers yet — tap + to add';

  @override
  String get emptyPurchasesTitle => 'No purchases yet — tap + to record one';

  @override
  String get billSaved => 'Bill saved';

  @override
  String get saveBill => 'Save Bill';

  @override
  String get saveAndShare => 'Save & Share PDF';

  @override
  String get cancelBill => 'Cancel Bill';

  @override
  String get voidPayment => 'Void Payment';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get discount => 'Discount';

  @override
  String get gst => 'GST';

  @override
  String get roundOff => 'Round off';

  @override
  String get total => 'Total';

  @override
  String get paidNow => 'Paid now';

  @override
  String get balanceDue => 'Balance due';

  @override
  String get call => 'Call';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String get statementPdf => 'Statement PDF';

  @override
  String get sharePdf => 'Share PDF';

  @override
  String lastBackupDays(int days) {
    return 'Last backup: $days days ago';
  }

  @override
  String get neverBackedUp => 'No backup taken yet';
}
