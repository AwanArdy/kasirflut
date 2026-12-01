import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../data/models/transaction_model.dart';
import '../../utils/currency_formatter.dart';

class ShiftReportPdfData {
  final bool isReportZ;
  final int paperWidthMm;
  final bool printDuplicate;
  final String outletName;
  final String cashierName;
  final String docNo;
  final String shiftName;
  final String printedAt;
  final int startingCashIdr;
  final int netSalesIdr;
  final int txCount;
  final int avgBasketIdr;
  final int cashTotal;
  final int cashCount;
  final int qrisTotal;
  final int qrisCount;
  final int debitTotal;
  final int debitCount;
  final int transferTotal;
  final int transferCount;
  final int nonCashTotalIdr;
  final int expectedDrawerCashIdr;
  final int actualDrawerCashIdr;
  final int diffCashIdr;

  const ShiftReportPdfData({
    required this.isReportZ,
    required this.paperWidthMm,
    this.printDuplicate = false,
    required this.outletName,
    required this.cashierName,
    required this.docNo,
    required this.shiftName,
    required this.printedAt,
    required this.startingCashIdr,
    required this.netSalesIdr,
    required this.txCount,
    required this.avgBasketIdr,
    required this.cashTotal,
    required this.cashCount,
    required this.qrisTotal,
    required this.qrisCount,
    required this.debitTotal,
    required this.debitCount,
    required this.transferTotal,
    required this.transferCount,
    required this.nonCashTotalIdr,
    required this.expectedDrawerCashIdr,
    required this.actualDrawerCashIdr,
    required this.diffCashIdr,
  });
}

class PdfReceiptService {
  PdfReceiptService._();

  /// Generate bytes PDF untuk Struk Transaksi (tinggi halaman finite sesuai jumlah item)
  static Future<Uint8List> buildTransactionReceiptPdf({
    required TransactionModel tx,
    required String outletName,
    required String cashierName,
    int paperWidthMm = 58,
  }) async {
    final doc = pw.Document(
      title: 'Struk ${tx.noNota}',
      author: 'TERATUR POS',
    );

    final fontRegular = pw.Font.courier();
    final fontBold = pw.Font.courierBold();
    final baseFontSize = paperWidthMm <= 58 ? 8.0 : 9.5;

    // Hitung tinggi halaman dinamis yang valid (anti double.infinity)
    final baseHeightMm = paperWidthMm <= 58 ? 105.0 : 115.0;
    final perItemHeightMm = paperWidthMm <= 58 ? 10.5 : 11.5;
    final calculatedHeightMm =
        baseHeightMm + (tx.items.length * perItemHeightMm);

    final pageFormat = PdfPageFormat(
      paperWidthMm * PdfPageFormat.mm,
      calculatedHeightMm * PdfPageFormat.mm,
      marginAll: 4 * PdfPageFormat.mm,
    );

    final orderTypeText = switch (tx.orderType) {
      'takeaway' => 'Takeaway',
      'delivery' => 'Delivery',
      _ => 'Dine In',
    };

    final paymentMethodText = switch (tx.paymentMethod) {
      'qris' => 'QRIS',
      'debit' => 'Kartu Debit',
      'bank_transfer' => 'Transfer Bank',
      _ => 'Tunai',
    };

    final customerDisplay =
        (tx.customerName != null && tx.customerName!.trim().isNotEmpty)
            ? tx.customerName!.trim()
            : 'Walk-in';

    final soldAtFormatted =
        DateFormat('dd MMM yyyy HH:mm:ss').format(tx.soldAt.toLocal());

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        theme: pw.ThemeData.withFont(
          base: fontRegular,
          bold: fontBold,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header Outlet
              pw.Center(
                child: pw.Column(
                  children: [
                    pw.Text(
                      'TERATUR POS',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseFontSize + 3,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      outletName,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: baseFontSize),
                    ),
                    pw.Text(
                      soldAtFormatted,
                      style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                    ),
                  ],
                ),
              ),
              _pdfDashedDivider(),

              // Info Nota
              _pdfMetaRow('No. Nota', tx.noNota, baseFontSize),
              _pdfMetaRow(
                'Pelanggan',
                '$customerDisplay ($orderTypeText)',
                baseFontSize,
              ),
              _pdfMetaRow('Kasir', cashierName, baseFontSize),
              _pdfDashedDivider(),

              // Daftar Item
              for (final item in tx.items) ...[
                pw.Text(
                  '${item.qty}x ${item.name}',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: baseFontSize,
                  ),
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '   @ ${formatRupiah(item.unitPriceIdr)}',
                      style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                    ),
                    pw.Text(
                      formatRupiah(item.lineTotalIdr),
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseFontSize,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
              ],

              _pdfDashedDivider(),

              // Ringkasan Biaya
              _pdfAmountRow(
                'Subtotal',
                formatRupiah(tx.subtotalIdr),
                baseFontSize,
              ),
              if (tx.discountIdr > 0)
                _pdfAmountRow(
                  'Diskon Promo',
                  '-${formatRupiah(tx.discountIdr)}',
                  baseFontSize,
                ),
              if (tx.taxIdr > 0)
                _pdfAmountRow(
                  'PB1 Restoran (10%)',
                  '+${formatRupiah(tx.taxIdr)}',
                  baseFontSize,
                ),

              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 0.8),
                ),
                child: _pdfAmountRow(
                  'TOTAL BAYAR',
                  formatRupiah(tx.totalIdr),
                  baseFontSize + 1,
                  bold: true,
                ),
              ),
              pw.SizedBox(height: 5),

              // Detail Pembayaran
              _pdfMetaRow('Metode Bayar', paymentMethodText, baseFontSize),
              if (tx.paymentMethod == 'cash') ...[
                _pdfMetaRow(
                  'Tunai Diterima',
                  formatRupiah(tx.amountReceivedIdr),
                  baseFontSize,
                ),
                _pdfMetaRow(
                  'Kembalian',
                  formatRupiah(tx.changeIdr),
                  baseFontSize,
                  boldValue: true,
                ),
              ],

              _pdfDashedDivider(),

              // Footer
              pw.Text(
                'Terima kasih atas kunjungan Anda!\nSimpan struk ini sebagai bukti pembayaran.',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: baseFontSize - 0.5),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// Generate bytes PDF untuk Laporan Shift X & Laporan Shift Z (58mm / 80mm)
  static Future<Uint8List> buildShiftReportPdf(
    ShiftReportPdfData data,
  ) async {
    final doc = pw.Document(
      title: '${data.isReportZ ? 'Laporan Z' : 'Laporan X'} ${data.docNo}',
      author: 'TERATUR POS',
    );

    final fontRegular = pw.Font.courier();
    final fontBold = pw.Font.courierBold();
    final baseFontSize = data.paperWidthMm <= 58 ? 7.8 : 9.2;
    final pageHeightMm = data.paperWidthMm <= 58 ? 205.0 : 225.0;

    final pageFormat = PdfPageFormat(
      data.paperWidthMm * PdfPageFormat.mm,
      pageHeightMm * PdfPageFormat.mm,
      marginAll: 4.5 * PdfPageFormat.mm,
    );

    final totalCopies = data.printDuplicate ? 2 : 1;

    for (int copyIndex = 0; copyIndex < totalCopies; copyIndex++) {
      final copyLabel = data.printDuplicate
          ? (copyIndex == 0
              ? 'LEMBAR 1: ARSIP KASIR'
              : 'LEMBAR 2: ARSIP OWNER')
          : null;

      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          theme: pw.ThemeData.withFont(
            base: fontRegular,
            bold: fontBold,
          ),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                if (copyLabel != null) ...[
                  pw.Center(
                    child: pw.Text(
                      '[$copyLabel]',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: baseFontSize - 0.5,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 3),
                ],

                // Store Header
                pw.Center(
                  child: pw.Column(
                    children: [
                      pw.Text(
                        data.outletName.toUpperCase(),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: baseFontSize + 2.5,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        'TERATUR POS - Cloud & Offline Ready',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                      ),
                    ],
                  ),
                ),

                _pdfDashedDivider(thick: true),

                // Banner Jenis Laporan (X vs Z)
                pw.Center(
                  child: pw.Column(
                    children: [
                      pw.Text(
                        data.isReportZ
                            ? '*** LAPORAN Z - TUTUP SHIFT RESMI ***'
                            : '*** LAPORAN X - AUDIT BERJALAN ***',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: baseFontSize + 0.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        data.isReportZ
                            ? 'REGISTER DI-RESET KE COUNTER 0'
                            : 'KAS REGISTER TETAP BERJALAN (TANPA RESET)',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: baseFontSize - 1),
                      ),
                    ],
                  ),
                ),

                _pdfDashedDivider(),

                // Metadata Shift
                _pdfMetaRow('No. Laporan:', data.docNo, baseFontSize),
                _pdfMetaRow('Kasir:', data.cashierName, baseFontSize),
                _pdfMetaRow('Sesi Shift:', data.shiftName, baseFontSize),
                _pdfMetaRow(
                    'Waktu Cetak:', '${data.printedAt} WIB', baseFontSize),

                _pdfDashedDivider(thick: true),

                // Section 1: Ringkasan Penjualan
                pw.Text(
                  '[ 1. RINGKASAN PENJUALAN ]',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: baseFontSize,
                  ),
                ),
                pw.SizedBox(height: 3),
                _pdfAmountRow(
                  'Modal Awal (Float)',
                  formatRupiah(data.startingCashIdr),
                  baseFontSize,
                ),
                _pdfAmountRow(
                  'Penjualan Bersih',
                  formatRupiah(data.netSalesIdr),
                  baseFontSize,
                ),
                _pdfDashedDivider(),
                _pdfAmountRow(
                  'TOTAL PENJUALAN:',
                  formatRupiah(data.netSalesIdr),
                  baseFontSize + 0.5,
                  bold: true,
                ),
                _pdfMetaRow(
                  'Total Struk:',
                  '${data.txCount} Struk (Avg: ${formatRupiah(data.avgBasketIdr)})',
                  baseFontSize,
                ),

                _pdfDashedDivider(thick: true),

                // Section 2: Rincian Metode Pembayaran
                pw.Text(
                  '[ 2. RINCIAN METODE PEMBAYARAN ]',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: baseFontSize,
                  ),
                ),
                pw.SizedBox(height: 3),
                _pdfAmountRow(
                  '1. Tunai (${data.cashCount} trx)',
                  formatRupiah(data.cashTotal),
                  baseFontSize,
                  boldValue: true,
                ),
                _pdfAmountRow(
                  '2. QRIS (${data.qrisCount} trx)',
                  formatRupiah(data.qrisTotal),
                  baseFontSize,
                  boldValue: true,
                ),
                _pdfAmountRow(
                  '3. Debit/EDC (${data.debitCount} trx)',
                  formatRupiah(data.debitTotal),
                  baseFontSize,
                  boldValue: true,
                ),
                _pdfAmountRow(
                  '4. Transfer (${data.transferCount} trx)',
                  formatRupiah(data.transferTotal),
                  baseFontSize,
                ),
                _pdfDashedDivider(),
                _pdfAmountRow(
                  'Total Non-Tunai:',
                  formatRupiah(data.nonCashTotalIdr),
                  baseFontSize,
                  bold: true,
                ),

                _pdfDashedDivider(thick: true),

                // Section 3: Rekonsiliasi Kas Laci
                pw.Text(
                  '[ 3. REKONSILIASI KAS LACI ]',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: baseFontSize,
                  ),
                ),
                pw.SizedBox(height: 3),
                _pdfAmountRow(
                  'Modal Awal Laci:',
                  formatRupiah(data.startingCashIdr),
                  baseFontSize,
                ),
                _pdfAmountRow(
                  'Penerimaan Tunai:',
                  '+ ${formatRupiah(data.cashTotal)}',
                  baseFontSize,
                ),
                _pdfDashedDivider(),
                _pdfAmountRow(
                  'Ekspektasi Sistem:',
                  formatRupiah(data.expectedDrawerCashIdr),
                  baseFontSize,
                  bold: true,
                ),
                _pdfAmountRow(
                  'Kas Fisik Aktual:',
                  formatRupiah(data.actualDrawerCashIdr),
                  baseFontSize,
                  bold: true,
                ),
                pw.SizedBox(height: 4),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 0.8),
                  ),
                  child: _pdfAmountRow(
                    'SELISIH KAS:',
                    data.diffCashIdr == 0
                        ? 'Rp0 [SEIMBANG]'
                        : '${data.diffCashIdr > 0 ? '+' : ''}${formatRupiah(data.diffCashIdr)}',
                    baseFontSize,
                    bold: true,
                  ),
                ),

                _pdfDashedDivider(thick: true),

                // Tanda Tangan
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text(
                              'Kasir Bertugas,',
                              style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                            ),
                            pw.SizedBox(height: 26),
                            pw.Text(
                              '( ${data.cashierName} )',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: baseFontSize - 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text(
                              'Supervisor / Mod,',
                              style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                            ),
                            pw.SizedBox(height: 26),
                            pw.Text(
                              '( ................ )',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: baseFontSize - 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                _pdfDashedDivider(),
                pw.Text(
                  'Simpan struk ini sebagai lampiran setor kas.\n--- TERATUR POS ---',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: baseFontSize - 0.5),
                ),
              ],
            );
          },
        ),
      );
    }

    return doc.save();
  }

  /// Simpan PDF ke file lokal lalu buka di PDF viewer sistem (aman di Android & Linux)
  static Future<void> previewAndPrintPdf({
    required Uint8List bytes,
    required String documentName,
  }) async {
    final safeName = documentName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: '$safeName.pdf');
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$safeName.pdf');
    await file.writeAsBytes(bytes, flush: true);

    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      await Printing.sharePdf(bytes: bytes, filename: '$safeName.pdf');
    }
  }

 /// Simpan / bagikan file PDF langsung
  static Future<void> shareOrDownloadPdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    final baseName = filename.endsWith('.pdf')
        ? filename.substring(0, filename.length - 4)
        : filename;
    final safeFilename =
        '${baseName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')}.pdf';

    if (kIsWeb || Platform.isAndroid || Platform.isIOS) {
      await Printing.sharePdf(
        bytes: bytes,
        filename: safeFilename,
      );
      return;
    }

    // Pada desktop Linux/Windows/macOS, simpan ke Downloads / Temp dan buka
    final dir = await getDownloadsDirectory() ?? await getTemporaryDirectory();
    final file = File('${dir.path}/$safeFilename');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    await OpenFilex.open(file.path);
  }
  static pw.Widget _pdfDashedDivider({bool thick = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Divider(
        height: 1,
        thickness: thick ? 1.0 : 0.6,
        borderStyle: pw.BorderStyle.dashed,
      ),
    );
  }

  static pw.Widget _pdfMetaRow(
    String label,
    String value,
    double fontSize, {
    bool boldValue = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(fontSize: fontSize),
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                font: boldValue ? pw.Font.courierBold() : pw.Font.courier(),
                fontSize: fontSize,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _pdfAmountRow(
    String label,
    String amount,
    double fontSize, {
    bool bold = false,
    bool boldValue = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: bold ? pw.Font.courierBold() : pw.Font.courier(),
                fontSize: fontSize,
              ),
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Text(
            amount,
            style: pw.TextStyle(
              font: (bold || boldValue)
                  ? pw.Font.courierBold()
                  : pw.Font.courier(),
              fontSize: fontSize,
            ),
          ),
        ],
      ),
    );
  }
}
