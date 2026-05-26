import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

List<pw.Widget> buildSensorDataTable(
  List<QueryDocumentSnapshot> docs,
  List<String>
  selectedSensors, // list of 'key' seperti 'air_temperature', 'humidity', dll
  List<Map<String, dynamic>> chartsConfig,
) {
  // Header tabel dalam Bahasa Inggris
  final headers = [
    'Date',
    'Time',
    ...selectedSensors.map((key) {
      final config = chartsConfig.firstWhere(
        (c) => c['key'] == key,
        orElse: () => {'title': key}, // fallback jika tidak ditemukan
      );
      return config['title'] as String;
    }),
  ];

  final dataRows = docs.map((doc) {
    final data = doc.data() as Map<String, dynamic>;
    final timestamp = (data['timestamp'] as Timestamp).toDate();

    return [
      DateFormat('dd/MM/yyyy').format(timestamp),
      DateFormat('HH:mm:ss').format(timestamp),
      // Mapping nilai berdasarkan key internal
      ...selectedSensors.map((key) {
        switch (key) {
          case 'air_temperature':
            return (data['temperature'] as num?)?.toStringAsFixed(1) ?? '-';
          case 'humidity':
            return (data['humidity'] as num?)?.toStringAsFixed(1) ?? '-';
          case 'water_temperature':
            return (data['w_temperature'] as num?)?.toStringAsFixed(1) ?? '-';
          case 'ph':
            return (data['ph'] as num?)?.toStringAsFixed(2) ?? '-';
          case 'tds':
            return (data['tds'] as num?)?.toStringAsFixed(0) ?? '-';
          case 'turbidity':
            return (data['turbidity'] as num?)?.toStringAsFixed(1) ?? '-';
          default:
            return '-';
        }
      }),
    ];
  }).toList();

  return [
    pw.Table.fromTextArray(
      headers: headers,
      data: dataRows,
      border: null,
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellHeight: 30,
      cellAlignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.centerLeft},
      cellPadding: const pw.EdgeInsets.all(8),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
    ),
  ];
}
