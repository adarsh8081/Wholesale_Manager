import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/features/scanner/domain/smart_scan_parser.dart';

void main() {
  group('SmartScanParser QR & Barcode', () {
    test('parses UPI payment QR payload with amount and note', () {
      const qr =
          'upi://pay?pa=sharma@okaxis&pn=Sharma%20Traders&am=1250.50&tn=Bill%20102';
      final res = SmartScanParser.parseQrOrBarcode(qr);

      expect(res.kind, QrPayloadKind.upiPayment);
      expect(res.upiPayeeAddress, 'sharma@okaxis');
      expect(res.upiPayeeName, 'Sharma Traders');
      expect(res.amountPaise, 125050);
      expect(res.note, 'Bill 102');
    });

    test('parses wholesale product JSON QR payload', () {
      const jsonQr =
          '{"name":"Toor Dal","brand":"Shakti","unit":"kg","price":"145.00","barcode":"8901234567890"}';
      final res = SmartScanParser.parseQrOrBarcode(jsonQr);

      expect(res.kind, QrPayloadKind.productJson);
      expect(res.productName, 'Toor Dal');
      expect(res.brand, 'Shakti');
      expect(res.unit, 'kg');
      expect(res.pricePaise, 14500);
      expect(res.barcode, '8901234567890');
    });

    test('parses numeric retail barcode', () {
      final res = SmartScanParser.parseQrOrBarcode('8901491101837');
      expect(res.kind, QrPayloadKind.barcode);
      expect(res.barcode, '8901491101837');
    });
  });

  group('SmartScanParser Bill OCR', () {
    test('extracts party, phone, GSTIN, invoice no, line items, and total', () {
      const sampleOcr = '''
Mahalaxmi Wholesale Kirana
Phone: +91 9876543210
GSTIN: 27ABCDE1234F1Z5
Invoice No: INV-2026-44
Sugar 5kg x 210.00 = 1050.00
Cooking Oil 2 box * 1450.50 = 2901.00
Grand Total: Rs. 3,951.00
''';
      final bill = SmartScanParser.parseBillOcrText(sampleOcr);

      expect(bill.partyName, 'Mahalaxmi Wholesale Kirana');
      expect(bill.phone, '9876543210');
      expect(bill.gstin, '27ABCDE1234F1Z5');
      expect(bill.invoiceNo, 'INV-2026-44');
      expect(bill.totalPaise, 395100);
      expect(bill.lines.length, 2);
      expect(bill.lines[0].name, 'Sugar');
      expect(bill.lines[0].qtyMilli, 5000);
      expect(bill.lines[0].ratePaise, 21000);
      expect(bill.lines[0].amountPaise, 105000);
    });
  });

  group('SmartScanParser Product OCR', () {
    test('extracts brand, product name, MRP, pack size, HSN, and barcode', () {
      const labelText = '''
Aashirvaad
Shudh Chakki Atta
5 kg
MRP Rs. 285.00
HSN: 1101
8901725123456
''';
      final prod = SmartScanParser.parseProductOcrText(labelText);

      expect(prod.brand, 'Aashirvaad');
      expect(prod.name, 'Shudh Chakki Atta');
      expect(prod.packSizeMilli, 5000);
      expect(prod.unit, 'kg');
      expect(prod.mrpPaise, 28500);
      expect(prod.hsn, '1101');
      expect(prod.barcode, '8901725123456');
    });
  });
}
