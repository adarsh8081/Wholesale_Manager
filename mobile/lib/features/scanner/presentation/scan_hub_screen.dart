import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../billing/data/billing_service.dart';
import '../../customers/data/customer_repository.dart';
import '../../products/data/product_repository.dart';
import '../../purchases/data/purchase_service.dart';
import '../../storage/data/local_vault_service.dart';
import '../data/ocr_service.dart';
import '../domain/smart_scan_parser.dart';

class _EditableScanLine {
  _EditableScanLine({
    required String name,
    required String qty,
    required String rate,
    this.matchedProductId,
  }) : nameCtrl = TextEditingController(text: name),
       qtyCtrl = TextEditingController(text: qty),
       rateCtrl = TextEditingController(text: rate);

  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController rateCtrl;
  int? matchedProductId;

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
  }
}

/// Unified offline scanner hub:
/// 1. Live QR / Barcode scanner (UPI QR, product JSON QR, EAN/UPC barcodes)
/// 2. Bill Photo OCR -> auto-parsed Customer Bill or Supplier Purchase + Vault copy
/// 3. Product Photo OCR -> auto-parsed Product + MRP/HSN/Barcode + Vault photo
class ScanHubScreen extends ConsumerStatefulWidget {
  const ScanHubScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<ScanHubScreen> createState() => _ScanHubScreenState();
}

class _ScanHubScreenState extends ConsumerState<ScanHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final ImagePicker _picker = ImagePicker();
  MobileScannerController? _scannerCtrl;
  bool _torchOn = false;
  bool _scannerPaused = false;
  ParsedQrResult? _qrResult;

  // Bill OCR state
  MediaAttachment? _billAttachment;
  String _billRawText = '';
  bool _billProcessing = false;
  bool _billSaving = false;
  bool _saveAsPurchase = false;
  int? _selectedCustomerId;
  int? _selectedSupplierId;
  final _billPartyCtrl = TextEditingController();
  final _billPhoneCtrl = TextEditingController();
  final _billInvoiceCtrl = TextEditingController();
  final _billGstinCtrl = TextEditingController();
  final _billPaidCtrl = TextEditingController(text: '0');
  final List<_EditableScanLine> _billLines = [];

  // Product OCR state
  MediaAttachment? _prodAttachment;
  String _prodRawText = '';
  bool _prodProcessing = false;
  bool _prodSaving = false;
  final _prodNameCtrl = TextEditingController();
  final _prodBrandCtrl = TextEditingController();
  final _prodBarcodeCtrl = TextEditingController();
  final _prodMrpCtrl = TextEditingController(text: '0');
  final _prodSellingCtrl = TextEditingController(text: '0');
  final _prodPurchaseCtrl = TextEditingController(text: '0');
  final _prodPackCtrl = TextEditingController(text: '1');
  final _prodStockCtrl = TextEditingController(text: '10');
  final _prodHsnCtrl = TextEditingController();
  String _prodUnit = 'pkt';

  @override
  void initState() {
    super.initState();
    final safeIdx = widget.initialTab.clamp(0, 2);
    _tabCtrl = TabController(length: 3, vsync: this, initialIndex: safeIdx);
    _scannerCtrl = MobileScannerController();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _scannerCtrl?.dispose();
    _billPartyCtrl.dispose();
    _billPhoneCtrl.dispose();
    _billInvoiceCtrl.dispose();
    _billGstinCtrl.dispose();
    _billPaidCtrl.dispose();
    for (final line in _billLines) {
      line.dispose();
    }
    _prodNameCtrl.dispose();
    _prodBrandCtrl.dispose();
    _prodBarcodeCtrl.dispose();
    _prodMrpCtrl.dispose();
    _prodSellingCtrl.dispose();
    _prodPurchaseCtrl.dispose();
    _prodPackCtrl.dispose();
    _prodStockCtrl.dispose();
    _prodHsnCtrl.dispose();
    super.dispose();
  }

  void _onQrDetect(BarcodeCapture capture) {
    if (_scannerPaused) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .firstWhere((v) => v.trim().isNotEmpty, orElse: () => '');
    if (raw.isEmpty) return;
    setState(() {
      _scannerPaused = true;
      _qrResult = SmartScanParser.parseQrOrBarcode(raw);
    });
  }

  Future<void> _showManualQrDialog() async {
    final ctrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter or Paste QR / Barcode'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: '8901234567890 or upi://pay?pa=shop@upi&pn=Store&am=500',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Analyze'),
          ),
        ],
      ),
    );
    if (raw != null && raw.trim().isNotEmpty && mounted) {
      setState(() {
        _scannerPaused = true;
        _qrResult = SmartScanParser.parseQrOrBarcode(raw);
      });
    }
  }

  Future<void> _captureBillImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (picked == null) return;
    setState(() => _billProcessing = true);
    try {
      final ocr = ref.read(ocrServiceProvider);
      final vault = ref.read(localVaultServiceProvider);
      final text = await ocr.extractTextFromFile(picked.path);
      final attachment = await vault.saveFile(
        source: File(picked.path),
        entityType: 'bill',
        kind: 'image',
        title: 'Scanned Bill Photo',
        extractedText: text,
      );
      final parsed = SmartScanParser.parseBillOcrText(text);
      final products = ref.read(activeProductsProvider).asData?.value ?? [];

      for (final old in _billLines) {
        old.dispose();
      }
      _billLines.clear();

      if (parsed.lines.isNotEmpty) {
        for (final line in parsed.lines) {
          final match = _findProductMatch(products, line.name);
          _billLines.add(
            _EditableScanLine(
              name: line.name,
              qty: Qty(line.qtyMilli).format(),
              rate: Money(line.ratePaise).toPlainString(),
              matchedProductId: match?.id,
            ),
          );
        }
      } else {
        final fallbackTotal = parsed.totalPaise ?? 0;
        _billLines.add(
          _EditableScanLine(
            name: 'Scanned Bill Item',
            qty: '1',
            rate: fallbackTotal > 0
                ? Money(fallbackTotal).toPlainString()
                : '0',
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _billAttachment = attachment;
        _billRawText = text;
        _billPartyCtrl.text = parsed.partyName ?? '';
        _billPhoneCtrl.text = parsed.phone ?? '';
        _billInvoiceCtrl.text = parsed.invoiceNo ?? '';
        _billGstinCtrl.text = parsed.gstin ?? '';
      });
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _billProcessing = false);
    }
  }

  Future<void> _captureProductImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    setState(() => _prodProcessing = true);
    try {
      final ocr = ref.read(ocrServiceProvider);
      final vault = ref.read(localVaultServiceProvider);
      final text = await ocr.extractTextFromFile(picked.path);
      final attachment = await vault.saveFile(
        source: File(picked.path),
        entityType: 'product',
        kind: 'image',
        title: 'Scanned Product Label',
        extractedText: text,
      );
      final parsed = SmartScanParser.parseProductOcrText(text);
      if (!mounted) return;
      setState(() {
        _prodAttachment = attachment;
        _prodRawText = text;
        _prodNameCtrl.text = parsed.name ?? '';
        _prodBrandCtrl.text = parsed.brand ?? '';
        _prodBarcodeCtrl.text = parsed.barcode ?? '';
        _prodHsnCtrl.text = parsed.hsn ?? '';
        final mrp = parsed.mrpPaise ?? 0;
        _prodMrpCtrl.text = mrp > 0 ? Money(mrp).toPlainString() : '0';
        _prodSellingCtrl.text = mrp > 0 ? Money(mrp).toPlainString() : '0';
        _prodPurchaseCtrl.text = mrp > 0
            ? Money((mrp * 85) ~/ 100).toPlainString()
            : '0';
        _prodPackCtrl.text = parsed.packSizeMilli != null
            ? Qty(parsed.packSizeMilli!).format()
            : '1';
        if (parsed.unit != null) {
          _prodUnit = switch (parsed.unit) {
            'ml' => 'litre',
            _ => parsed.unit!,
          };
        }
      });
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _prodProcessing = false);
    }
  }

  Product? _findProductMatch(List<Product> products, String name) {
    final needle = name.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final p in products) {
      final pName = p.name.trim().toLowerCase();
      if (pName == needle || pName.contains(needle) || needle.contains(pName)) {
        return p;
      }
    }
    return null;
  }

  Future<void> _saveScannedBill() async {
    if (_billLines.isEmpty) {
      showErrorSnackBar(context, 'Add at least one item line first');
      return;
    }
    setState(() => _billSaving = true);
    try {
      final productRepo = ref.read(productRepositoryProvider);
      final existingProducts =
          ref.read(activeProductsProvider).asData?.value ?? [];
      final resolvedLines = <({int productId, int qtyMilli, int ratePaise})>[];

      for (final line in _billLines) {
        final name = line.nameCtrl.text.trim();
        if (name.isEmpty) continue;
        final qtyMilli = Qty.parse(
          line.qtyCtrl.text.trim().isEmpty ? '1' : line.qtyCtrl.text.trim(),
        ).milli;
        final ratePaise = Money.parse(
          line.rateCtrl.text.trim().isEmpty ? '0' : line.rateCtrl.text.trim(),
        ).paise;
        if (qtyMilli <= 0) continue;

        var pid =
            line.matchedProductId ??
            _findProductMatch(existingProducts, name)?.id;
        pid ??= await productRepo.addProduct(
          ProductDraft(
            name: name,
            brand: '',
            category: '',
            unit: 'pkt',
            packSizeMilli: 1000,
            hsn: '',
            gstRateBp: 0,
            purchasePricePaise: _saveAsPurchase
                ? ratePaise
                : (ratePaise * 85) ~/ 100,
            sellingPricePaise: ratePaise,
            mrpPaise: ratePaise,
            openingStockMilli: _saveAsPurchase ? 0 : qtyMilli,
            reorderLevelMilli: 5000,
          ),
        );
        resolvedLines.add((
          productId: pid,
          qtyMilli: qtyMilli,
          ratePaise: ratePaise,
        ));
      }

      if (resolvedLines.isEmpty) {
        throw const AppException(
          'EMPTY_LINES',
          'Enter valid items & quantities',
        );
      }

      final paidPaise = Money.parse(
        _billPaidCtrl.text.trim().isEmpty ? '0' : _billPaidCtrl.text.trim(),
      ).paise;

      if (_saveAsPurchase) {
        int? supplierId = _selectedSupplierId;
        final partyName = _billPartyCtrl.text.trim();
        if (supplierId == null && partyName.isNotEmpty) {
          supplierId = await ref
              .read(purchaseServiceProvider)
              .upsertSupplier(
                SupplierDraft(
                  name: partyName,
                  phone: _billPhoneCtrl.text.trim(),
                  gstin: _billGstinCtrl.text.trim(),
                ),
              );
        }
        final purchaseId = await ref
            .read(purchaseServiceProvider)
            .createPurchase(
              supplierId: supplierId,
              invoiceNo: _billInvoiceCtrl.text.trim(),
              paidPaise: paidPaise,
              notes: 'Captured via Bill OCR Scan',
              attachmentPath: _billAttachment?.filePath,
              lines: resolvedLines
                  .map(
                    (l) => PurchaseLineDraft(
                      productId: l.productId,
                      qtyMilli: l.qtyMilli,
                      costPaise: l.ratePaise,
                    ),
                  )
                  .toList(),
            );
        if (mounted) {
          ref.invalidate(mediaVaultStreamProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Purchase #$purchaseId saved & stock added'),
            ),
          );
          context.pop();
        }
      } else {
        int? customerId = _selectedCustomerId;
        if (customerId == null) {
          final partyName = _billPartyCtrl.text.trim().isEmpty
              ? 'Walk-in Customer'
              : _billPartyCtrl.text.trim();
          final cleanPhone = _billPhoneCtrl.text.replaceAll(
            RegExp(r'[^0-9]'),
            '',
          );
          customerId = await ref
              .read(customerRepositoryProvider)
              .addCustomer(
                CustomerDraft(
                  name: partyName,
                  phone: cleanPhone.length == 10 ? cleanPhone : '',
                  gstin: _billGstinCtrl.text.trim(),
                ),
              );
        }
        final res = await ref
            .read(billingServiceProvider)
            .createBill(
              BillDraft(
                customerId: customerId,
                billDate: DateTime.now(),
                initialPaymentPaise: paidPaise,
                notes: _billInvoiceCtrl.text.trim().isEmpty
                    ? 'Captured via Bill OCR Scan'
                    : 'Scan Ref: ${_billInvoiceCtrl.text.trim()}',
                attachmentPath: _billAttachment?.filePath,
                lines: resolvedLines
                    .map(
                      (l) => BillLineDraft(
                        productId: l.productId,
                        qtyMilli: l.qtyMilli,
                        ratePaise: l.ratePaise,
                      ),
                    )
                    .toList(),
              ),
            );
        if (mounted) {
          ref.invalidate(mediaVaultStreamProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Bill ${res.billNo} saved with photo in Vault'),
            ),
          );
          context.pushReplacement('/bills/${res.billId}');
        }
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _billSaving = false);
    }
  }

  Future<void> _saveScannedProduct() async {
    setState(() => _prodSaving = true);
    try {
      final name = _prodNameCtrl.text.trim();
      if (name.isEmpty) {
        throw const AppException('INVALID_NAME', 'Enter product name');
      }
      final newId = await ref
          .read(productRepositoryProvider)
          .addProduct(
            ProductDraft(
              name: name,
              brand: _prodBrandCtrl.text.trim(),
              category: '',
              unit: _prodUnit,
              packSizeMilli: Qty.parse(
                _prodPackCtrl.text.trim().isEmpty
                    ? '1'
                    : _prodPackCtrl.text.trim(),
              ).milli,
              hsn: _prodHsnCtrl.text.trim(),
              gstRateBp: 0,
              barcode: _prodBarcodeCtrl.text.trim(),
              imagePath: _prodAttachment?.filePath,
              purchasePricePaise: Money.parse(
                _prodPurchaseCtrl.text.trim().isEmpty
                    ? '0'
                    : _prodPurchaseCtrl.text.trim(),
              ).paise,
              sellingPricePaise: Money.parse(
                _prodSellingCtrl.text.trim().isEmpty
                    ? '0'
                    : _prodSellingCtrl.text.trim(),
              ).paise,
              mrpPaise: Money.parse(
                _prodMrpCtrl.text.trim().isEmpty
                    ? '0'
                    : _prodMrpCtrl.text.trim(),
              ).paise,
              openingStockMilli: Qty.parse(
                _prodStockCtrl.text.trim().isEmpty
                    ? '0'
                    : _prodStockCtrl.text.trim(),
              ).milli,
              reorderLevelMilli: 5000,
            ),
          );
      if (mounted) {
        ref.invalidate(mediaVaultStreamProvider);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$name saved to Stock & Vault')));
        context.pushReplacement('/stock/$newId');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _prodSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Scan & OCR'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.qr_code_scanner), text: 'QR / Barcode'),
            Tab(icon: Icon(Icons.receipt_long), text: 'Bill OCR'),
            Tab(icon: Icon(Icons.inventory_2), text: 'Product OCR'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [_buildQrTab(), _buildBillOcrTab(), _buildProductOcrTab()],
      ),
    );
  }

  Widget _buildQrTab() {
    final products = ref.watch(activeProductsProvider).asData?.value ?? [];
    final qr = _qrResult;

    return ListView(
      padding: const EdgeInsets.all(AppTheme.space16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: SizedBox(
            height: 270,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_scannerCtrl != null)
                  MobileScanner(
                    controller: _scannerCtrl!,
                    onDetect: _onQrDetect,
                    errorBuilder: (context, error) => Container(
                      color: const Color(0xFF102A1E),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(AppTheme.space16),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white70,
                            size: 40,
                          ),
                          SizedBox(height: AppTheme.space8),
                          Text(
                            'Camera unavailable on this device/simulator. Use "Enter QR / Barcode" below.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                Center(
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _scannerPaused ? AppTheme.accent : Colors.white,
                        width: 2.5,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Row(
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          _scannerCtrl?.toggleTorch();
                          setState(() => _torchOn = !_torchOn);
                        },
                        icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
                        label: Text(_torchOn ? 'Torch On' : 'Torch'),
                      ),
                      const SizedBox(width: AppTheme.space8),
                      if (_scannerPaused)
                        FilledButton.icon(
                          onPressed: () => setState(() {
                            _scannerPaused = false;
                            _qrResult = null;
                          }),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Scan Again'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.space12),
        OutlinedButton.icon(
          onPressed: _showManualQrDialog,
          icon: const Icon(Icons.keyboard),
          label: const Text('Enter or Paste QR / Barcode Manually'),
        ),
        const SizedBox(height: AppTheme.space16),
        if (qr == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(AppTheme.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Supported Offline Scans',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Product Barcodes (EAN-13, UPC, Code-128) -> Find or Add Stock',
                  ),
                  Text(
                    '• UPI Payment QR (upi://pay?...) -> Pay or Log Payment',
                  ),
                  Text(
                    '• Wholesale Product JSON QR -> Auto-fill product details',
                  ),
                ],
              ),
            ),
          )
        else
          _buildQrResultCard(qr, products),
      ],
    );
  }

  Widget _buildQrResultCard(ParsedQrResult qr, List<Product> products) {
    final code = qr.barcode ?? qr.raw;
    final matched = products.where((p) => p.barcode == code).firstOrNull;

    return FadeSlideIn(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle, color: AppTheme.success),
                  const SizedBox(width: AppTheme.space8),
                  Text(switch (qr.kind) {
                    QrPayloadKind.upiPayment => 'UPI Payment QR Detected',
                    QrPayloadKind.productJson => 'Product QR Detected',
                    QrPayloadKind.barcode => 'Barcode Detected',
                    QrPayloadKind.rawText => 'QR Text Detected',
                  }, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: AppTheme.space8),
              if (qr.kind == QrPayloadKind.upiPayment) ...[
                Text('Payee: ${qr.upiPayeeName ?? '-'}'),
                Text('UPI ID: ${qr.upiPayeeAddress ?? '-'}'),
                if (qr.amountPaise != null)
                  Text(
                    'Amount: ${Money(qr.amountPaise!).format()}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                const SizedBox(height: AppTheme.space12),
                FilledButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(qr.raw);
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                  icon: const Icon(Icons.currency_rupee),
                  label: const Text('Open in UPI App'),
                ),
              ] else if (matched != null) ...[
                Text(
                  matched.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'In Stock: ${Qty(matched.stockMilli).format(unit: matched.unit)} · '
                  'Selling: ${Money(matched.sellingPricePaise).format()}',
                ),
                const SizedBox(height: AppTheme.space12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.push('/stock/${matched.id}'),
                        child: const Text('Open Item'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => context.go('/bill/new'),
                        child: const Text('New Bill'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Text('Scanned Value: $code'),
                if (qr.productName != null) Text('Name: ${qr.productName}'),
                if (qr.pricePaise != null)
                  Text('Price: ${Money(qr.pricePaise!).format()}'),
                const SizedBox(height: AppTheme.space12),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _prodBarcodeCtrl.text = code;
                      if (qr.productName != null) {
                        _prodNameCtrl.text = qr.productName!;
                      }
                      if (qr.brand != null) {
                        _prodBrandCtrl.text = qr.brand!;
                      }
                      if (qr.pricePaise != null) {
                        _prodSellingCtrl.text = Money(qr.pricePaise!)
                            .toPlainString();
                        _prodMrpCtrl.text = Money(qr.pricePaise!)
                            .toPlainString();
                      }
                      if (qr.unit != null) _prodUnit = qr.unit!;
                    });
                    _tabCtrl.animateTo(2);
                  },
                  icon: const Icon(Icons.add_box_outlined),
                  label: const Text('Add as New Product'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBillOcrTab() {
    final customers = ref.watch(customerSummariesProvider).asData?.value ?? [];
    final suppliers = ref.watch(suppliersListProvider).asData?.value ?? [];
    final totalPaise = _billLines.fold<int>(0, (sum, l) {
      final q = Qty.parse(l.qtyCtrl.text.isEmpty ? '0' : l.qtyCtrl.text).milli;
      final r = Money.parse(l.rateCtrl.text.isEmpty ? '0' : l.rateCtrl.text)
          .paise;
      return sum + mulRound(q, r);
    });

    return ListView(
      padding: const EdgeInsets.all(AppTheme.space16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Capture or Pick Bill Image',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: AppTheme.space4),
                const Text(
                  'Image is stored locally in WholesaleMedia/bills/ and text is extracted 100% offline via ML Kit.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: AppTheme.space12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _billProcessing
                            ? null
                            : () => _captureBillImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Take Photo'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _billProcessing
                            ? null
                            : () => _captureBillImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
                if (_billProcessing) ...[
                  const SizedBox(height: AppTheme.space12),
                  const LinearProgressIndicator(),
                ],
                if (_billAttachment != null) ...[
                  const SizedBox(height: AppTheme.space12),
                  InkWell(
                    onTap: () => showPhotoViewer(
                      context,
                      File(_billAttachment!.filePath),
                      title: 'Stored Bill Photo',
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_billAttachment!.filePath),
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.space12),
        if (_billRawText.isNotEmpty)
          Card(
            child: ExpansionTile(
              title: const Text('Extracted OCR Text'),
              childrenPadding: const EdgeInsets.all(AppTheme.space12),
              children: [SelectableText(_billRawText)],
            ),
          ),
        const SizedBox(height: AppTheme.space12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Customer Bill')),
                    ButtonSegment(
                      value: true,
                      label: Text('Supplier Purchase'),
                    ),
                  ],
                  selected: {_saveAsPurchase},
                  onSelectionChanged: (s) =>
                      setState(() => _saveAsPurchase = s.first),
                ),
                const SizedBox(height: AppTheme.space12),
                if (!_saveAsPurchase && customers.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedCustomerId,
                    decoration: const InputDecoration(
                      labelText: 'Link Existing Customer (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Create / Use Party Name Below'),
                      ),
                      ...customers.map(
                        (c) => DropdownMenuItem<int?>(
                          value: c.customer.id,
                          child: Text(c.customer.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedCustomerId = v),
                  )
                else if (_saveAsPurchase && suppliers.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedSupplierId,
                    decoration: const InputDecoration(
                      labelText: 'Link Existing Supplier (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Create / Use Supplier Name Below'),
                      ),
                      ...suppliers.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _selectedSupplierId = v),
                  ),
                const SizedBox(height: AppTheme.space8),
                TextField(
                  controller: _billPartyCtrl,
                  decoration: InputDecoration(
                    labelText: _saveAsPurchase
                        ? 'Supplier Name'
                        : 'Party / Shop Name',
                  ),
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _billPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _billInvoiceCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Invoice No',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _billGstinCtrl,
                        decoration: const InputDecoration(labelText: 'GSTIN'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _billPaidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Paid Now ₹',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Extracted Line Items',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _billLines.add(
                          _EditableScanLine(name: '', qty: '1', rate: '0'),
                        );
                      }),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Line'),
                    ),
                  ],
                ),
                ..._billLines.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final l = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppTheme.space8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: l.nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Item',
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: l.qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(labelText: 'Qty'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: l.rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Rate ₹',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() {
                            _billLines.removeAt(idx).dispose();
                          }),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Parsed Total',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      Money(totalPaise).format(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space12),
                FilledButton.icon(
                  onPressed: _billSaving ? null : _saveScannedBill,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    _billSaving
                        ? 'Saving...'
                        : _saveAsPurchase
                        ? 'Save Purchase & Update Stock'
                        : 'Save Bill & Attach Vault Photo',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductOcrTab() {
    const units = ['kg', 'g', 'pkt', 'box', 'carton', 'litre', 'pcs'];

    return ListView(
      padding: const EdgeInsets.all(AppTheme.space16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Snap Product Pack / Label',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: AppTheme.space4),
                const Text(
                  'Extracts Name, MRP, Weight, HSN, & Barcode and stores the photo inside WholesaleMedia/products/.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: AppTheme.space12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _prodProcessing
                            ? null
                            : () => _captureProductImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Take Photo'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _prodProcessing
                            ? null
                            : () => _captureProductImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
                if (_prodProcessing) ...[
                  const SizedBox(height: AppTheme.space12),
                  const LinearProgressIndicator(),
                ],
                if (_prodAttachment != null) ...[
                  const SizedBox(height: AppTheme.space12),
                  InkWell(
                    onTap: () => showPhotoViewer(
                      context,
                      File(_prodAttachment!.filePath),
                      title: 'Stored Product Photo',
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_prodAttachment!.filePath),
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.space12),
        if (_prodRawText.isNotEmpty)
          Card(
            child: ExpansionTile(
              title: const Text('Extracted Label Text'),
              childrenPadding: const EdgeInsets.all(AppTheme.space12),
              children: [SelectableText(_prodRawText)],
            ),
          ),
        const SizedBox(height: AppTheme.space12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _prodNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product Name *',
                  ),
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prodBrandCtrl,
                        decoration: const InputDecoration(labelText: 'Brand'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _prodBarcodeCtrl,
                        decoration: const InputDecoration(labelText: 'Barcode'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: units.contains(_prodUnit)
                            ? _prodUnit
                            : 'pkt',
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: units
                            .map(
                              (u) => DropdownMenuItem(value: u, child: Text(u)),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _prodUnit = v ?? 'pkt'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _prodPackCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Pack Size',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prodPurchaseCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Purchase ₹',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _prodSellingCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Selling ₹',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _prodMrpCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'MRP ₹'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prodStockCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Opening Stock',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: TextField(
                        controller: _prodHsnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'HSN Code',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space16),
                FilledButton.icon(
                  onPressed: _prodSaving ? null : _saveScannedProduct,
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: Text(
                    _prodSaving ? 'Saving...' : 'Save Product & Photo to Stock',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
