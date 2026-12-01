import 'dart:convert';
import 'dart:io';

Future<String> saveCsvFile({
  required String filename,
  required String csvContent,
}) async {
  Directory targetDir;

  if (Platform.isAndroid) {
    final publicDownload = Directory('/storage/emulated/0/Download');
    targetDir = await publicDownload.exists()
        ? publicDownload
        : Directory.systemTemp;
  } else if (Platform.isWindows) {
    final userProfile = Platform.environment['USERPROFILE'] ?? '';
    final downloads = Directory('$userProfile\\Downloads');
    targetDir =
        await downloads.exists() ? downloads : Directory.systemTemp;
  } else {
    // Linux & macOS
    final home = Platform.environment['HOME'] ?? '';
    final downloads = Directory('$home/Downloads');
    targetDir =
        await downloads.exists() ? downloads : Directory.systemTemp;
  }

  final separator = Platform.isWindows ? '\\' : '/';
  final filePath = '${targetDir.path}$separator$filename';
  final file = File(filePath);

  // Tambahkan UTF-8 BOM (\uFEFF) agar karakter terbaca rapi di spreadsheet
  await file.writeAsString('\uFEFF$csvContent', encoding: utf8);
  return file.path;
}
