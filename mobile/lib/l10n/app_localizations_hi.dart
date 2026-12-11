// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'होलसेल मैनेजर';

  @override
  String get navHome => 'होम';

  @override
  String get navNewBill => 'नया बिल';

  @override
  String get navCustomers => 'ग्राहक';

  @override
  String get navStock => 'स्टॉक';

  @override
  String get navMore => 'और';

  @override
  String get todaysSales => 'आज की बिक्री';

  @override
  String get thisMonthSales => 'इस महीने';

  @override
  String get totalPending => 'कुल बकाया';

  @override
  String get overdueAmount => 'ओवरड्यू';

  @override
  String get lowStockCount => 'कम स्टॉक';

  @override
  String get addPayment => 'पेमेंट दर्ज करें';

  @override
  String get topOverdueCustomers => 'प्रमुख बकाया ग्राहक';

  @override
  String get noOverdueCustomers => 'कोई बकाया ओवरड्यू नहीं है';

  @override
  String get searchProductsHint => 'प्रोडक्ट या ब्रांड खोजें';

  @override
  String get searchCustomersHint => 'ग्राहक, दुकान, फोन या क्षेत्र खोजें';

  @override
  String get searchBillsHint => 'बिल नंबर या ग्राहक खोजें';

  @override
  String get lowStockFilter => 'कम स्टॉक';

  @override
  String get overdueFilter => 'ओवरड्यू';

  @override
  String get allAreas => 'सभी क्षेत्र';

  @override
  String get addProduct => 'प्रोडक्ट जोड़ें';

  @override
  String get editProduct => 'प्रोडक्ट बदलें';

  @override
  String get addCustomer => 'ग्राहक जोड़ें';

  @override
  String get editCustomer => 'ग्राहक बदलें';

  @override
  String get adjustStock => 'स्टॉक सुधारें';

  @override
  String get save => 'सेव करें';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get delete => 'निष्क्रिय करें';

  @override
  String get confirm => 'पुष्टि करें';

  @override
  String get bills => 'बिल';

  @override
  String get purchases => 'खरीद';

  @override
  String get suppliers => 'सप्लायर';

  @override
  String get reports => 'रिपोर्ट';

  @override
  String get alerts => 'अलर्ट';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get backupRestore => 'बैकअप और रीस्टोर';

  @override
  String get diagnostics => 'डायग्नोस्टिक्स और जांच';

  @override
  String get language => 'भाषा';

  @override
  String get english => 'English';

  @override
  String get hindi => 'हिन्दी';

  @override
  String get emptyStockTitle => 'कोई प्रोडक्ट नहीं — जोड़ने के लिए + दबाएँ';

  @override
  String get emptyCustomersTitle => 'कोई ग्राहक नहीं — जोड़ने के लिए + दबाएँ';

  @override
  String get emptyBillsTitle => 'कोई बिल नहीं — नया बिल बनाएं';

  @override
  String get emptySuppliersTitle => 'कोई सप्लायर नहीं — जोड़ने के लिए + दबाएँ';

  @override
  String get emptyPurchasesTitle => 'कोई खरीद नहीं — जोड़ने के लिए + दबाएँ';

  @override
  String get billSaved => 'बिल सेव हो गया';

  @override
  String get saveBill => 'बिल सेव करें';

  @override
  String get saveAndShare => 'सेव और PDF शेयर करें';

  @override
  String get cancelBill => 'बिल रद्द करें';

  @override
  String get voidPayment => 'पेमेंट रद्द करें';

  @override
  String get subtotal => 'सबटोटल';

  @override
  String get discount => 'छूट';

  @override
  String get gst => 'जीएसटी';

  @override
  String get roundOff => 'राउंड ऑफ';

  @override
  String get total => 'कुल राशि';

  @override
  String get paidNow => 'अभी भुगतान';

  @override
  String get balanceDue => 'बकाया राशि';

  @override
  String get call => 'कॉल करें';

  @override
  String get whatsapp => 'व्हाट्सएप';

  @override
  String get statementPdf => 'स्टेटमेंट PDF';

  @override
  String get sharePdf => 'PDF शेयर करें';

  @override
  String lastBackupDays(int days) {
    return 'अंतिम बैकअप: $days दिन पहले';
  }

  @override
  String get neverBackedUp => 'अभी तक कोई बैकअप नहीं लिया गया';
}
