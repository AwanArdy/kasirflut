import 'csv_saver_stub.dart'
    if (dart.library.io) 'csv_saver_io.dart'
    if (dart.library.html) 'csv_saver_web.dart';

class CsvExportRow {
  final String noNota;
  final String waktu;
  final String kasir;
  final String tipeOrder;
  final String pelanggan;
  final String rincianItem;
  final String metodePembayaran;
  final String status;
  final int subtotalIdr;
  final int diskonIdr;
  final int pajakIdr;
  final int totalIdr;
  final String referensi;

  const CsvExportRow({
    required this.noNota,
    required this.waktu,
    required this.kasir,
    required this.tipeOrder,
    required this.pelanggan,
    required this.rincianItem,
    required this.metodePembayaran,
    required this.status,
    required this.subtotalIdr,
    required this.diskonIdr,
    required this.pajakIdr,
    required this.totalIdr,
    required this.referensi,
  });
}

class CsvExportResult {
  final String csvContent;
  final String savedLocation;
  final int rowCount;

  const CsvExportResult({
    required this.csvContent,
    required this.savedLocation,
    required this.rowCount,
  });
}

class CsvExportService {
  static String _escapeCell(Object? value) {
    final raw = (value ?? '').toString();
    if (raw.contains(',') ||
        raw.contains('"') ||
        raw.contains('\n') ||
        raw.contains('\r')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }

  static String buildTransactionsCsv(List<CsvExportRow> rows) {
    final buffer = StringBuffer();

    buffer.writeln([
      'No_Nota',
      'Waktu_Transaksi',
      'Kasir',
      'Tipe_Order',
      'Pelanggan',
      'Rincian_Item',
      'Metode_Pembayaran',
      'Status',
      'Subtotal_IDR',
      'Diskon_IDR',
      'Pajak_IDR',
      'Total_IDR',
      'Referensi_Server',
    ].join(','));

    for (final row in rows) {
      buffer.writeln([
        _escapeCell(row.noNota),
        _escapeCell(row.waktu),
        _escapeCell(row.kasir),
        _escapeCell(row.tipeOrder),
        _escapeCell(row.pelanggan),
        _escapeCell(row.rincianItem),
        _escapeCell(row.metodePembayaran),
        _escapeCell(row.status),
        row.subtotalIdr,
        row.diskonIdr,
        row.pajakIdr,
        row.totalIdr,
        _escapeCell(row.referensi),
      ].join(','));
    }

    return buffer.toString();
  }

  static Future<CsvExportResult> exportTransactions({
    required String filename,
    required List<CsvExportRow> rows,
  }) async {
    final csvContent = buildTransactionsCsv(rows);
    final savedLocation = await saveCsvFile(
      filename: filename,
      csvContent: csvContent,
    );

    return CsvExportResult(
      csvContent: csvContent,
      savedLocation: savedLocation,
      rowCount: rows.length,
    );
  }
}
