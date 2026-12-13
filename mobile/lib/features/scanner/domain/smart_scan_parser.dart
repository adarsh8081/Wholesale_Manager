import 'dart:convert';

import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';

enum QrPayloadKind { upiPayment, productJson, barcode, rawText }

class ParsedQrResult {
  const ParsedQrResult({
    required this.kind,
    required this.raw,
    this.upiPayeeAddress,
    this.upiPayeeName,
    this.amountPaise,
    this.note,
    this.barcode,
    this.productName,
    this.brand,
    this.pricePaise,
    this.unit,
  });

  final QrPayloadKind kind;
  final String raw;
  final String? upiPayeeAddress;
  final String? upiPayeeName;
  final int? amountPaise;
  final String? note;
  final String? barcode;
  final String? productName;
  final String? brand;
  final int? pricePaise;
  final String? unit;
}

class ParsedBillLine {
  const ParsedBillLine({
    required this.name,
    required this.qtyMilli,
    required this.ratePaise,
    required this.amountPaise,
  });

  final String name;
  final int qtyMilli;
  final int ratePaise;
  final int amountPaise;
}

class ParsedBillOcr {
  const ParsedBillOcr({
    required this.rawText,
    this.invoiceNo,
    this.partyName,
    this.phone,
    this.gstin,
    this.totalPaise,
    this.lines = const [],
  });

  final String rawText;
  final String? invoiceNo;
  final String? partyName;
  final String? phone;
  final String? gstin;
  final int? totalPaise;
  final List<ParsedBillLine> lines;
}

class ParsedProductOcr {
  const ParsedProductOcr({
    required this.rawText,
    this.name,
    this.brand,
    this.mrpPaise,
    this.packSizeMilli,
    this.unit,
    this.hsn,
    this.barcode,
  });

  final String rawText;
  final String? name;
  final String? brand;
  final int? mrpPaise;
  final int? packSizeMilli;
  final String? unit;
  final String? hsn;
  final String? barcode;
}

/// Pure Dart offline parser for QR/barcodes and OCR-extracted bill & product text.
class SmartScanParser {
  const SmartScanParser._();

  static ParsedQrResult parseQrOrBarcode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('upi://pay')) {
      final uri = Uri.tryParse(trimmed);
      final pa = uri?.queryParameters['pa'];
      final pn = uri?.queryParameters['pn'];
      final amStr = uri?.queryParameters['am'];
      final tn = uri?.queryParameters['tn'];
      final am = amStr != null ? Money.tryParse(amStr)?.paise : null;
      return ParsedQrResult(
        kind: QrPayloadKind.upiPayment,
        raw: trimmed,
        upiPayeeAddress: pa,
        upiPayeeName: pn,
        amountPaise: am,
        note: tn,
      );
    }

    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final name = decoded['name']?.toString();
          final brand = decoded['brand']?.toString();
          final unit = decoded['unit']?.toString();
          final priceStr =
              decoded['price']?.toString() ?? decoded['mrp']?.toString();
          final pricePaise = priceStr != null
              ? Money.tryParse(priceStr)?.paise
              : null;
          final barcode =
              decoded['barcode']?.toString() ?? decoded['sku']?.toString();
          if (name != null && name.isNotEmpty) {
            return ParsedQrResult(
              kind: QrPayloadKind.productJson,
              raw: trimmed,
              productName: name,
              brand: brand,
              unit: unit,
              pricePaise: pricePaise,
              barcode: barcode,
            );
          }
        }
      } catch (_) {
        // Not valid JSON; fall through.
      }
    }

    if (RegExp(r'^[A-Za-z0-9\-_]{6,32}$').hasMatch(trimmed)) {
      return ParsedQrResult(
        kind: QrPayloadKind.barcode,
        raw: trimmed,
        barcode: trimmed,
      );
    }

    return ParsedQrResult(kind: QrPayloadKind.rawText, raw: trimmed);
  }

  /// Extracts invoice/bill details, line items, and totals from OCR text.
  static ParsedBillOcr parseBillOcrText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    String? invoiceNo;
    String? partyName;
    String? phone;
    String? gstin;
    int? totalPaise;
    final parsedLines = <ParsedBillLine>[];

    final gstRegex = RegExp(r'\b\d{2}[A-Z]{5}\d{4}[A-Z]\d[Z\d][A-Z\d]\b');
    final phoneRegex = RegExp(r'(?:\+91[\-\s]?)?\b([6-9]\d{9})\b');
    final invRegex = RegExp(
      r'\b(?:bill|invoice|inv|receipt)\s*(?:no\.?\s*[:#]?|#|:\s*)\s*([A-Z0-9\-/]{2,24})\b',
      caseSensitive: false,
    );
    final totalRegex = RegExp(
      r'(?:grand\s*total|net\s*(?:amount|payable)|total\s*(?:amount|due)?)\s*[:\-]?\s*(?:rs\.?|inr|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    final lineItemRegex = RegExp(
      r'^(.+?)\s+(\d+(?:\.\d{1,3})?)\s*(?:kg|g|gm|pkt|box|carton|ltr|l|pcs)?\s*[x×*@]\s*(?:rs\.?|₹)?\s*(\d+(?:\.\d{1,2})?)(?:\s*=?\s*(?:rs\.?|₹)?\s*([\d,]+(?:\.\d{1,2})?))?$',
      caseSensitive: false,
    );
    final fallbackLineRegex = RegExp(
      r'^([A-Za-z][A-Za-z0-9\s\.\-]{2,40})\s+(\d+(?:\.\d{1,3})?)\s+([\d,]+(?:\.\d{1,2})?)\s+([\d,]+(?:\.\d{1,2})?)$',
    );

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      gstin ??= gstRegex.firstMatch(line.toUpperCase())?.group(0);
      phone ??= phoneRegex.firstMatch(line)?.group(1);
      invoiceNo ??= invRegex.firstMatch(line)?.group(1);

      final totMatch = totalRegex.firstMatch(line);
      if (totMatch != null) {
        final parsed = Money.tryParse(totMatch.group(1)!);
        if (parsed != null) totalPaise = parsed.paise;
        continue;
      }

      final m1 = lineItemRegex.firstMatch(line);
      if (m1 != null) {
        final itemName = m1.group(1)!.trim();
        final q = Qty.tryParse(m1.group(2)!)?.milli;
        final r = Money.tryParse(m1.group(3)!)?.paise;
        final amt = m1.group(4) != null
            ? Money.tryParse(m1.group(4)!)?.paise
            : (q != null && r != null ? mulRound(q, r) : null);
        if (q != null && q > 0 && r != null && amt != null) {
          parsedLines.add(
            ParsedBillLine(
              name: itemName,
              qtyMilli: q,
              ratePaise: r,
              amountPaise: amt,
            ),
          );
        }
        continue;
      }

      final m2 = fallbackLineRegex.firstMatch(line);
      if (m2 != null) {
        final itemName = m2.group(1)!.trim();
        final q = Qty.tryParse(m2.group(2)!)?.milli;
        final r = Money.tryParse(m2.group(3)!)?.paise;
        final amt = Money.tryParse(m2.group(4)!)?.paise;
        if (q != null && q > 0 && r != null && amt != null) {
          parsedLines.add(
            ParsedBillLine(
              name: itemName,
              qtyMilli: q,
              ratePaise: r,
              amountPaise: amt,
            ),
          );
        }
        continue;
      }

      if (partyName == null &&
          i <= 3 &&
          !line.toLowerCase().contains('invoice') &&
          !line.toLowerCase().contains('tax') &&
          !line.toLowerCase().contains('gstin') &&
          RegExp(r'[A-Za-z]{3,}').hasMatch(line)) {
        partyName = line;
      }
    }

    totalPaise ??= parsedLines.isEmpty
        ? null
        : parsedLines.fold<int>(0, (s, l) => s + l.amountPaise);

    return ParsedBillOcr(
      rawText: rawText,
      invoiceNo: invoiceNo,
      partyName: partyName,
      phone: phone,
      gstin: gstin,
      totalPaise: totalPaise,
      lines: parsedLines,
    );
  }

  /// Extracts product name, brand, MRP, unit/pack size, HSN, and barcode from OCR text.
  static ParsedProductOcr parseProductOcrText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    String? name;
    String? brand;
    int? mrpPaise;
    int? packSizeMilli;
    String? unit;
    String? hsn;
    String? barcode;

    final mrpRegex = RegExp(
      r'(?:m\.?r\.?p\.?|price)\s*[:\-]?\s*(?:rs\.?|inr|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    final qtyUnitRegex = RegExp(
      r'\b(\d+(?:\.\d{1,3})?)\s*(kg|kgs|g|gm|grams|ml|ltr|l|litre|pkt|pcs|box|carton)\b',
      caseSensitive: false,
    );
    final hsnRegex = RegExp(r'hsn\s*[:\-]?\s*(\d{4,8})', caseSensitive: false);
    final barcodeRegex = RegExp(r'\b(\d{8,14})\b');

    for (final line in lines) {
      if (mrpPaise == null) {
        final m = mrpRegex.firstMatch(line);
        if (m != null) {
          mrpPaise = Money.tryParse(m.group(1)!)?.paise;
        }
      }
      if (unit == null) {
        final qm = qtyUnitRegex.firstMatch(line);
        if (qm != null) {
          packSizeMilli = Qty.tryParse(qm.group(1)!)?.milli;
          unit = _normalizeUnit(qm.group(2)!);
        }
      }
      hsn ??= hsnRegex.firstMatch(line)?.group(1);
      barcode ??= barcodeRegex.firstMatch(line)?.group(1);

      final lower = line.toLowerCase();
      if (!lower.contains('mrp') &&
          !lower.contains('mfg') &&
          !lower.contains('exp') &&
          !lower.contains('batch') &&
          RegExp(r'[A-Za-z]{3,}').hasMatch(line)) {
        if (brand == null && lines.length > 1 && line.split(' ').length <= 2) {
          brand = line;
        } else {
          name ??= line;
        }
      }
    }

    name ??= brand;
    if (name == brand) brand = null;

    return ParsedProductOcr(
      rawText: rawText,
      name: name,
      brand: brand,
      mrpPaise: mrpPaise,
      packSizeMilli: packSizeMilli,
      unit: unit,
      hsn: hsn,
      barcode: barcode,
    );
  }

  static String _normalizeUnit(String raw) {
    final u = raw.toLowerCase();
    return switch (u) {
      'kg' || 'kgs' => 'kg',
      'g' || 'gm' || 'grams' => 'g',
      'l' || 'ltr' || 'litre' => 'litre',
      'ml' => 'g',
      'pcs' => 'pcs',
      'box' => 'box',
      'carton' => 'carton',
      _ => 'pkt',
    };
  }
}
