import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'firebase_services.dart';

class PdfExportService {
  static const int maxRowsPerChunk = 400;
  static const int queryLimitPerFetch = 800;
  static const int hardLimitTotalRows = 8000;

  static Future<void> exportToPdf({
    required DateTime fromDate,
    required DateTime toDate,
    String? deviceId,
    required List<String> selectedSensors,
    required BuildContext context,
    required List<Uint8List> chartImages,
    required List<Map<String, dynamic>> chartsConfig,
  }) async {
    try {
      final List<QueryDocumentSnapshot> allDocs = await _fetchDataInBatches(
        fromDate: fromDate,
        toDate: toDate,
        deviceId: deviceId,
      );

      if (allDocs.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No data found in the selected range'),
            ),
          );
        }
        return;
      }

      allDocs.sort((a, b) {
        final tsA = a['timestamp'] as Timestamp;
        final tsB = b['timestamp'] as Timestamp;
        return tsA.compareTo(tsB);
      });

      if (allDocs.length > hardLimitTotalRows) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Data terlalu banyak (${allDocs.length} baris). '
                'Hanya ${hardLimitTotalRows} baris terbaru yang diekspor.',
              ),
            ),
          );
        }
        allDocs.removeRange(hardLimitTotalRows, allDocs.length);
      }

      Uint8List? logoBytes;
      try {
        final ByteData data = await rootBundle.load('assets/3.png');
        logoBytes = data.buffer.asUint8List();
      } catch (_) {}

      final pdf = pw.Document();

      final commonHeader = pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'SmartPond Sensor Data Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Period: ${DateFormat('dd MMMM yyyy').format(fromDate)} - ${DateFormat('dd MMMM yyyy').format(toDate)}',
            style: const pw.TextStyle(fontSize: 14),
          ),
          if (deviceId != null)
            pw.Text(
              'Device ID: $deviceId',
              style: const pw.TextStyle(fontSize: 14),
            ),
          pw.Divider(thickness: 2),
          pw.SizedBox(height: 20),
        ],
      );

      pw.Widget commonFooter(pw.Context context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
        ),
      );

      // Cover page
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(50),
          build: (ctx) => pw.Column(
            children: [
              commonHeader,
              pw.Spacer(),
              pw.Center(
                child: logoBytes != null
                    ? pw.Image(
                        pw.MemoryImage(logoBytes),
                        width: 440,
                        height: 280,
                        fit: pw.BoxFit.contain,
                      )
                    : pw.Container(
                        width: 440,
                        height: 280,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.grey600),
                        ),
                        child: pw.Center(
                          child: pw.Text(
                            'SmartPond Logo',
                            style: pw.TextStyle(
                              fontSize: 18,
                              color: PdfColors.grey600,
                            ),
                          ),
                        ),
                      ),
              ),
              pw.Spacer(),
              commonFooter(ctx),
            ],
          ),
        ),
      );

      // Chart pages
      for (final key in selectedSensors) {
        final configIndex = chartsConfig.indexWhere((c) => c['key'] == key);
        if (configIndex == -1) continue;

        final bytes = configIndex < chartImages.length
            ? chartImages[configIndex]
            : Uint8List(0);
        final title = chartsConfig[configIndex]['title'] as String;

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(40),
            build: (ctx) => pw.Column(
              children: [
                commonHeader,
                pw.Text(
                  'Chart: $title',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Center(
                  child: bytes.isNotEmpty
                      ? pw.Image(
                          pw.MemoryImage(bytes),
                          width: 440,
                          height: 280,
                          fit: pw.BoxFit.contain,
                        )
                      : pw.Container(
                          width: 440,
                          height: 280,
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey600),
                          ),
                          child: pw.Center(
                            child: pw.Text(
                              'Chart not available',
                              style: const pw.TextStyle(
                                fontSize: 16,
                                color: PdfColors.red,
                              ),
                            ),
                          ),
                        ),
                ),
                pw.Spacer(),
                commonFooter(ctx),
              ],
            ),
          ),
        );
      }

      // Table pages
      final tableWidgets = _buildChunkedSensorDataTable(
        docs: allDocs,
        selectedSensors: selectedSensors,
        chartsConfig: chartsConfig,
      );

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 60),
          maxPages: 2000,
          header: (ctx) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Sensor Data Table',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Period: ${DateFormat('dd MMMM yyyy').format(fromDate)} - ${DateFormat('dd MMMM yyyy').format(toDate)}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
                if (deviceId != null)
                  pw.Text(
                    'Device ID: $deviceId',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                pw.Divider(),
              ],
            ),
          ),
          footer: commonFooter,
          build: (_) => tableWidgets,
        ),
      );

      final directory = await getTemporaryDirectory();
      final filePath =
          '${directory.path}/smartpond_report_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      await Share.shareXFiles(
        [XFile(filePath)],
        text:
            'SmartPond Report - ${DateFormat('dd-MM-yyyy').format(DateTime.now())}',
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF generated and ready to share!')),
        );
      }
    } catch (e, stack) {
      debugPrint('PDF Export Error: $e\n$stack');
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal membuat PDF: $e')));
      }
    }
  }

  static Future<List<QueryDocumentSnapshot>> _fetchDataInBatches({
    required DateTime fromDate,
    required DateTime toDate,
    String? deviceId,
  }) async {
    List<QueryDocumentSnapshot> allDocs = [];
    DocumentSnapshot? lastDoc;

    Query query = FirebaseServices.historyCollection
        .where(
          'timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(fromDate),
        )
        .where(
          'timestamp',
          isLessThanOrEqualTo: Timestamp.fromDate(
            toDate.add(const Duration(days: 1)),
          ),
        )
        .orderBy('timestamp');

    if (deviceId != null) {
      query = query.where('deviceId', isEqualTo: deviceId);
    }

    while (true) {
      var q = query.limit(queryLimitPerFetch);
      if (lastDoc != null) {
        q = q.startAfterDocument(lastDoc);
      }

      final snap = await q.get();
      if (snap.docs.isEmpty) break;

      allDocs.addAll(snap.docs);
      lastDoc = snap.docs.last;

      if (allDocs.length >= hardLimitTotalRows) break;
    }

    return allDocs;
  }

  static List<pw.Widget> _buildChunkedSensorDataTable({
    required List<QueryDocumentSnapshot> docs,
    required List<String> selectedSensors,
    required List<Map<String, dynamic>> chartsConfig,
  }) {
    final headers = [
      'Date',
      'Time',
      ...selectedSensors.map((key) {
        final config = chartsConfig.firstWhere(
          (c) => c['key'] == key,
          orElse: () => {'title': key},
        );
        return config['title'] as String;
      }),
    ];

    final List<pw.Widget> widgets = [];

    for (int start = 0; start < docs.length; start += maxRowsPerChunk) {
      final end = (start + maxRowsPerChunk).clamp(0, docs.length);
      final chunkDocs = docs.sublist(start, end);

      final dataRows = chunkDocs.map<pw.TableRow>((doc) {
        final dataMap = doc.data() as Map<String, dynamic>;
        final ts = (dataMap['timestamp'] as Timestamp).toDate();

        return pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                DateFormat('dd/MM/yyyy').format(ts),
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                DateFormat('HH:mm:ss').format(ts),
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
            ...selectedSensors.map((key) {
              String value = '-';
              switch (key) {
                case 'air_temperature':
                  value =
                      (dataMap['temperature'] as num?)?.toStringAsFixed(1) ??
                      '-';
                  break;
                case 'humidity':
                  value =
                      (dataMap['humidity'] as num?)?.toStringAsFixed(1) ?? '-';
                  break;
                case 'water_temperature':
                  value =
                      (dataMap['w_temperature'] as num?)?.toStringAsFixed(1) ??
                      '-';
                  break;
                case 'ph':
                  value = (dataMap['ph'] as num?)?.toStringAsFixed(2) ?? '-';
                  break;
                case 'tds':
                  value = (dataMap['tds'] as num?)?.toStringAsFixed(0) ?? '-';
                  break;
                case 'turbidity':
                  value =
                      (dataMap['turbidity'] as num?)?.toStringAsFixed(1) ?? '-';
                  break;
              }
              return pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(
                  value,
                  style: const pw.TextStyle(fontSize: 9),
                  maxLines: 2,
                  overflow: pw.TextOverflow.visible,
                ),
              );
            }),
          ],
        );
      }).toList();

      widgets.add(
        pw.Table(
          border: null,
          defaultColumnWidth: const pw.FlexColumnWidth(),
          children: [
            if (start == 0)
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: headers
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          h,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ...dataRows,
          ],
        ),
      );

      if (end < docs.length) {
        widgets.add(pw.SizedBox(height: 12));
      }
    }

    return widgets;
  }
}
