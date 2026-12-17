import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Byte PDF tabel laporan: judul, subjudul, header, baris, catatan kaki.
Future<Uint8List> buatPdfTabel({
  required String judul,
  required String subjudul,
  required List<String> headers,
  required List<List<String>> rows,
  String? footnote,
}) async {
  final base = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'),
  );
  final tebal = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'),
  );
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: base, bold: tebal),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => [
        pw.Text(
          judul,
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(subjudul, style: const pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: rows,
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
        ),
        if (footnote != null) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            footnote,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ],
    ),
  );
  // ponytail: doc.save() kompresi sinkron di sini agar bisa diuji; ukuran
  // laporan kecil (<1 MB), ganti kompresi asli bila PDF jadi besar.
  return doc.save();
}

/// Simpan file sementara lalu buka sheet "Bagikan" (Excel/PDF laporan).
Future<void> bagikanFile({
  required String nama,
  required Uint8List bytes,
  required String mimeType,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$nama');
  // Sinkron: async I/O dart:io tidak selesai di zona FakeAsync saat widget test.
  file.writeAsBytesSync(bytes);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
  );
}
