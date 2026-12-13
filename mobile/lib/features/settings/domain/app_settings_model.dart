/// Typed representation of `app_settings` key-value configuration.
class BusinessSettings {
  const BusinessSettings({
    this.businessName = 'Wholesale Manager',
    this.businessAddress = '',
    this.businessPhone = '',
    this.gstin = '',
    this.billPrefix = 'INV',
    this.gstEnabled = false,
    this.pricesIncludeTax = false,
    this.allowNegativeStock = true,
    this.roundOff = true,
    this.defaultDueDays = 7,
    this.language = 'en',
    this.notifyTime = '09:00',
    this.pinHash = '',
    this.pinSalt = '',
    this.biometricsEnabled = false,
    this.activeUserId = '',
    this.pdfPaperSize = 'A4',
    this.lastBackupAtMs = 0,
  });

  final String businessName;
  final String businessAddress;
  final String businessPhone;
  final String gstin;
  final String billPrefix;
  final bool gstEnabled;
  final bool pricesIncludeTax;
  final bool allowNegativeStock;
  final bool roundOff;
  final int defaultDueDays;
  final String language;
  final String notifyTime;
  final String pinHash;
  final String pinSalt;
  final bool biometricsEnabled;
  final String activeUserId;
  final String pdfPaperSize;
  final int lastBackupAtMs;

  bool get hasPin => pinHash.isNotEmpty;
  bool get isLoggedIn => activeUserId.isNotEmpty;

  factory BusinessSettings.fromMap(Map<String, String> map) {
    return BusinessSettings(
      businessName: map['business_name']?.isNotEmpty == true
          ? map['business_name']!
          : 'Wholesale Manager',
      businessAddress: map['business_address'] ?? '',
      businessPhone: map['business_phone'] ?? '',
      gstin: map['gstin'] ?? '',
      billPrefix: map['bill_prefix']?.isNotEmpty == true
          ? map['bill_prefix']!
          : 'INV',
      gstEnabled: map['gst_enabled'] == '1',
      pricesIncludeTax: map['prices_include_tax'] == '1',
      allowNegativeStock: map['allow_negative_stock'] != '0',
      roundOff: map['round_off'] != '0',
      defaultDueDays: int.tryParse(map['default_due_days'] ?? '7') ?? 7,
      language: map['language'] == 'hi' ? 'hi' : 'en',
      notifyTime: map['notify_time']?.isNotEmpty == true
          ? map['notify_time']!
          : '09:00',
      pinHash: map['pin_hash'] ?? '',
      pinSalt: map['pin_salt'] ?? '',
      biometricsEnabled: map['biometrics_enabled'] == '1',
      activeUserId: map['active_user_id'] ?? '',
      pdfPaperSize: map['pdf_paper_size'] == 'A5' ? 'A5' : 'A4',
      lastBackupAtMs: int.tryParse(map['last_backup_at'] ?? '0') ?? 0,
    );
  }

  Map<String, String> toMap() => {
    'business_name': businessName,
    'business_address': businessAddress,
    'business_phone': businessPhone,
    'gstin': gstin,
    'bill_prefix': billPrefix,
    'gst_enabled': gstEnabled ? '1' : '0',
    'prices_include_tax': pricesIncludeTax ? '1' : '0',
    'allow_negative_stock': allowNegativeStock ? '1' : '0',
    'round_off': roundOff ? '1' : '0',
    'default_due_days': defaultDueDays.toString(),
    'language': language,
    'notify_time': notifyTime,
    'pin_hash': pinHash,
    'pin_salt': pinSalt,
    'biometrics_enabled': biometricsEnabled ? '1' : '0',
    'active_user_id': activeUserId,
    'pdf_paper_size': pdfPaperSize,
    'last_backup_at': lastBackupAtMs.toString(),
  };

  BusinessSettings copyWith({
    String? businessName,
    String? businessAddress,
    String? businessPhone,
    String? gstin,
    String? billPrefix,
    bool? gstEnabled,
    bool? pricesIncludeTax,
    bool? allowNegativeStock,
    bool? roundOff,
    int? defaultDueDays,
    String? language,
    String? notifyTime,
    String? pinHash,
    String? pinSalt,
    bool? biometricsEnabled,
    String? activeUserId,
    String? pdfPaperSize,
    int? lastBackupAtMs,
  }) {
    return BusinessSettings(
      businessName: businessName ?? this.businessName,
      businessAddress: businessAddress ?? this.businessAddress,
      businessPhone: businessPhone ?? this.businessPhone,
      gstin: gstin ?? this.gstin,
      billPrefix: billPrefix ?? this.billPrefix,
      gstEnabled: gstEnabled ?? this.gstEnabled,
      pricesIncludeTax: pricesIncludeTax ?? this.pricesIncludeTax,
      allowNegativeStock: allowNegativeStock ?? this.allowNegativeStock,
      roundOff: roundOff ?? this.roundOff,
      defaultDueDays: defaultDueDays ?? this.defaultDueDays,
      language: language ?? this.language,
      notifyTime: notifyTime ?? this.notifyTime,
      pinHash: pinHash ?? this.pinHash,
      pinSalt: pinSalt ?? this.pinSalt,
      biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      activeUserId: activeUserId ?? this.activeUserId,
      pdfPaperSize: pdfPaperSize ?? this.pdfPaperSize,
      lastBackupAtMs: lastBackupAtMs ?? this.lastBackupAtMs,
    );
  }
}
