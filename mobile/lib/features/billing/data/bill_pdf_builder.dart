import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/db/app_database.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../settings/domain/app_settings_model.dart';

class BillPdfBuilder {
  BillPdfBuilder._();

  static String _pdfMoney(int paise) =>
      Money(paise).format(showDecimals: true, symbol: 'Rs. ');

  /// Converts whole rupees into Indian numbering words (Crore / Lakh / Thousand / Hundred).
  static String amountInWords(int paise) {
    final rupees = paise ~/ 100;
    final remPaise = paise % 100;
    if (rupees == 0 && remPaise == 0) return 'Zero Rupees Only';
    final words = StringBuffer(_convertIndianInt(rupees));
    words.write(' Rupees');
    if (remPaise > 0) {
      words.write(' and ${_convertIndianInt(remPaise)} Paise');
    }
    words.write(' Only');
    return words.toString().trim();
  }

  static String _convertIndianInt(int n) {
    if (n == 0) return 'Zero';
    const ones = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    const tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    String twoDigits(int num) {
      if (num < 20) return ones[num];
      final t = tens[num ~/ 10];
      final o = ones[num % 10];
      return o.isEmpty ? t : '$t $o';
    }

    String threeDigits(int num) {
      if (num < 100) return twoDigits(num);
      final h = '${ones[num ~/ 100]} Hundred';
      final r = num % 100;
      return r == 0 ? h : '$h ${twoDigits(r)}';
    }

    final parts = <String>[];
    var rem = n;
    final crores = rem ~/ 10000000;
    rem %= 10000000;
    final lakhs = rem ~/ 100000;
    rem %= 100000;
    final thousands = rem ~/ 1000;
    rem %= 1000;

    if (crores > 0) parts.add('${_convertIndianInt(crores)} Crore');
    if (lakhs > 0) parts.add('${twoDigits(lakhs)} Lakh');
    if (thousands > 0) parts.add('${twoDigits(thousands)} Thousand');
    if (rem > 0) parts.add(threeDigits(rem));
    return parts.join(' ');
  }

  static Future<Uint8List> buildInvoice({
    required Bill bill,
    required Customer customer,
    required List<BillItem> items,
    required BusinessSettings settings,
  }) async {
    final doc = pw.Document();
    final pageFormat = settings.pdfPaperSize == 'A5'
        ? PdfPageFormat.a5
        : PdfPageFormat.a4;

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      settings.businessName,
                      style: const pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (settings.businessAddress.isNotEmpty)
                      pw.Text(settings.businessAddress),
                    if (settings.businessPhone.isNotEmpty)
                      pw.Text('Ph: ${settings.businessPhone}'),
                    if (settings.gstin.isNotEmpty)
                      pw.Text('GSTIN: ${settings.gstin}'),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    bill.status == 'CANCELLED'
                        ? 'CANCELLED INVOICE'
                        : 'INVOICE',
                    style: const pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(bill.billNo),
                  pw.Text(
                    'Date: ${AppDates.formatDisplayEpoch(bill.billDate)}',
                  ),
                  if (bill.dueDate != null)
                    pw.Text(
                      'Due: ${AppDates.formatDisplayEpoch(bill.dueDate!)}',
                    ),
                ],
              ),
            ],
          ),
          pw.Divider(height: 20),
          pw.Text(
            'BILL TO: ${customer.shopName?.isNotEmpty == true ? customer.shopName! : customer.name}',
            style: const pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          if (customer.shopName?.isNotEmpty == true) pw.Text(customer.name),
          if (customer.address?.isNotEmpty == true) pw.Text(customer.address!),
          if (customer.phone?.isNotEmpty == true)
            pw.Text('Ph: ${customer.phone}'),
          if (customer.gstin?.isNotEmpty == true)
            pw.Text('GSTIN: ${customer.gstin}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              '#',
              'Item',
              'Qty',
              'Rate',
              if (settings.gstEnabled) 'Tax',
              'Amount',
            ],
            data: [
              for (var i = 0; i < items.length; i++)
                [
                  '${i + 1}',
                  items[i].productName,
                  Qty(items[i].qtyMilli).format(unit: items[i].unit),
                  _pdfMoney(items[i].ratePaise),
                  if (settings.gstEnabled) _pdfMoney(items[i].taxPaise),
                  _pdfMoney(items[i].lineTotalPaise),
                ],
            ],
            headerStyle: const pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 220,
              child: pw.Column(
                children: [
                  _totalRow('Subtotal', _pdfMoney(bill.subtotalPaise)),
                  if (bill.discountPaise > 0)
                    _totalRow('Discount', '-${_pdfMoney(bill.discountPaise)}'),
                  if (bill.taxPaise > 0)
                    _totalRow('GST', _pdfMoney(bill.taxPaise)),
                  if (bill.roundOffPaise != 0)
                    _totalRow('Round off', _pdfMoney(bill.roundOffPaise)),
                  pw.Divider(),
                  _totalRow('Total', _pdfMoney(bill.totalPaise), bold: true),
                  _totalRow('Paid', _pdfMoney(bill.paidPaise)),
                  _totalRow(
                    'Balance due',
                    _pdfMoney(bill.totalPaise - bill.paidPaise),
                    bold: true,
                  ),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Amount in words: ${amountInWords(bill.totalPaise)}',
            style: const pw.TextStyle(
              fontSize: 10,
              fontStyle: pw.FontStyle.italic,
            ),
          ),
          if (bill.notes?.isNotEmpty == true) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'Notes: ${bill.notes}',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
          pw.SizedBox(height: 16),
          pw.Text(
            'Thank you for your business.',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _totalRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: 10,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  static Future<Uint8List> buildCustomerStatement({
    required Customer customer,
    required List<Bill> bills,
    required List<Payment> payments,
    required int closingBalancePaise,
    required BusinessSettings settings,
  }) async {
    final doc = pw.Document();
    final entries = <({int dateMs, String label, int debitPaise, int creditPaise})>[
      ...bills
          .where((b) => b.status != 'CANCELLED')
          .map(
            (b) => (
              dateMs: b.billDate,
              label: b.billNo,
              debitPaise: b.totalPaise,
              creditPaise: 0,
            ),
          ),
      ...payments
          .where((p) => p.isVoid == 0)
          .map(
            (p) => (
              dateMs: p.paidOn,
              label:
                  'Payment (${p.mode})${p.reference?.isNotEmpty == true ? ' · ${p.reference}' : ''}',
              debitPaise: 0,
              creditPaise: p.amountPaise,
            ),
          ),
    ]..sort((a, b) => a.dateMs.compareTo(b.dateMs));

    var running = customer.openingBalancePaise;
    final rows = <List<String>>[
      [
        '-',
        'Opening balance',
        customer.openingBalancePaise >= 0
            ? _pdfMoney(customer.openingBalancePaise)
            : '-',
        customer.openingBalancePaise < 0
            ? _pdfMoney(-customer.openingBalancePaise)
            : '-',
        _pdfMoney(running),
      ],
    ];
    for (final e in entries) {
      running += e.debitPaise - e.creditPaise;
      rows.add([
        AppDates.formatDisplayEpoch(e.dateMs),
        e.label,
        e.debitPaise > 0 ? _pdfMoney(e.debitPaise) : '-',
        e.creditPaise > 0 ? _pdfMoney(e.creditPaise) : '-',
        _pdfMoney(running),
      ]);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          pw.Text(
            settings.businessName,
            style: const pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.Text(
            'Statement: ${customer.shopName?.isNotEmpty == true ? customer.shopName! : customer.name}',
            style: const pw.TextStyle(fontSize: 14),
          ),
          if (customer.phone?.isNotEmpty == true)
            pw.Text('Ph: ${customer.phone}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Date',
              'Particulars',
              'Debit',
              'Credit',
              'Balance',
            ],
            data: rows,
            headerStyle: const pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Closing balance: ${_pdfMoney(closingBalancePaise)}',
            style: const pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }
}
