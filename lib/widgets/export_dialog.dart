import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as excel;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/firebase_services.dart';
import '../services/pdf_export_service.dart';

class ExportDialog extends StatefulWidget {
  final String? deviceId;
  final List<Uint8List> chartImages;
  final List<Map<String, dynamic>> chartsConfig;
  final List<String> currentSelectedSensors;
  final String? currentSelectedDeviceId;
  final Map<String, String>? availableDevices;

  const ExportDialog({
    super.key,
    required this.deviceId,
    required this.chartImages,
    required this.chartsConfig,
    required this.currentSelectedSensors,
    required this.currentSelectedDeviceId,
    this.availableDevices,
  });

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  DateTime? _fromDate;
  DateTime? _toDate;

  String? _exportDeviceId;
  List<String> _exportSensors = [];

  String? _displayDeviceId;
  List<String> _displaySensors = [];

  bool _isExporting = false;

  String _selectedExportFormat = 'CSV';

  bool get _hasMultipleDevices => (widget.availableDevices?.length ?? 0) > 1;

  @override
  void initState() {
    super.initState();

    _displaySensors = List.from(widget.currentSelectedSensors);
    _displayDeviceId = widget.currentSelectedDeviceId;

    _exportSensors = List.from(widget.currentSelectedSensors);
    _exportDeviceId = widget.currentSelectedDeviceId;

    // Auto-select jika hanya 1 device (untuk admin/user)
    if (!_hasMultipleDevices &&
        widget.availableDevices != null &&
        widget.availableDevices!.isNotEmpty) {
      final singleId = widget.availableDevices!.keys.first;
      _displayDeviceId = singleId;
      _exportDeviceId = singleId;
    }
  }

  Widget _datePresetButton(String label, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.blue),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.blue, fontSize: 14),
        textAlign: TextAlign.center,
      ),
    );
  }

  Future<void> _showCustomRangePicker() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(start: _fromDate!, end: _toDate!)
          : null,
      helpText: 'Select Date Range',
      cancelText: 'CANCEL',
      confirmText: 'OK',
      useRootNavigator: false,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: Colors.blue),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                  maxHeight: 620,
                ),
                child: child!,
              ),
            ],
          ),
        );
      },
    );

    if (picked != null) {
      setState(() {
        _fromDate = picked.start;
        _toDate = picked.end;
      });
    }
  }

  Future<void> _performExport() async {
    if (_fromDate == null || _toDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select date range (From - To)')),
      );
      return;
    }
    if (_exportSensors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one sensor to export'),
        ),
      );
      return;
    }

    setState(() => _isExporting = true);

    try {
      if (_selectedExportFormat == 'CSV') {
        await _exportToCsv();
      } else if (_selectedExportFormat == 'PDF') {
        await _exportToPdf();
      } else if (_selectedExportFormat == 'Excel') {
        await _exportToExcel();
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportToCsv() async {
    Query query = FirebaseServices.historyCollection;

    if (_exportDeviceId != null) {
      query = query.where('deviceId', isEqualTo: _exportDeviceId);
    }

    query = query
        .where(
          'timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(_fromDate!),
        )
        .where(
          'timestamp',
          isLessThanOrEqualTo: Timestamp.fromDate(
            _toDate!.add(const Duration(days: 1)),
          ),
        )
        .orderBy('timestamp', descending: true);

    final snapshot = await query.get();

    if (snapshot.docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data found in the selected range')),
      );
      return;
    }

    final List<QueryDocumentSnapshot> sortedDocs = List.from(snapshot.docs);
    sortedDocs.sort(
      (a, b) =>
          (a['timestamp'] as Timestamp).compareTo(b['timestamp'] as Timestamp),
    );

    List<List<dynamic>> csvData = [
      [
        'Timestamp',
        'Device ID',
        'Device Name',
        ..._exportSensors.map(
          (key) =>
              widget.chartsConfig.firstWhere((c) => c['key'] == key)['title']
                  as String,
        ),
      ],
    ];

    for (var doc in sortedDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final timestamp = (data['timestamp'] as Timestamp).toDate();
      final deviceId = data['deviceId'] as String? ?? '-';
      final deviceName = widget.availableDevices?[deviceId] ?? 'Unknown';

      final row = [
        DateFormat('dd/MM/yyyy HH:mm:ss').format(timestamp),
        deviceId,
        deviceName,
        ..._exportSensors.map((key) {
          switch (key) {
            case 'air_temperature':
              return data['temperature']?.toString() ?? '';
            case 'humidity':
              return data['humidity']?.toString() ?? '';
            case 'water_temperature':
              return data['w_temperature']?.toString() ?? '';
            case 'ph':
              return data['ph']?.toString() ?? '';
            case 'tds':
              return data['tds']?.toString() ?? '';
            case 'turbidity':
              return data['turbidity']?.toString() ?? '';
            default:
              return '';
          }
        }),
      ];
      csvData.add(row);
    }

    final csv = const ListToCsvConverter().convert(csvData);
    final directory = await getTemporaryDirectory();
    final path =
        '${directory.path}/smartpond_data_${DateTime.now().millisecondsSinceEpoch}.csv';
    final file = File(path);
    await file.writeAsString(csv);

    await Share.shareXFiles([
      XFile(path),
    ], text: 'SmartPond Sensor Data Export');

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('CSV exported successfully!')));
  }

  Future<void> _exportToPdf() async {
    await PdfExportService.exportToPdf(
      fromDate: _fromDate!,
      toDate: _toDate!,
      deviceId: _exportDeviceId ?? widget.deviceId,
      selectedSensors: _exportSensors,
      context: context,
      chartImages: widget.chartImages,
      chartsConfig: widget.chartsConfig,
    );
  }

  Future<void> _exportToExcel() async {
    Query query = FirebaseServices.historyCollection;

    if (_exportDeviceId != null) {
      query = query.where('deviceId', isEqualTo: _exportDeviceId);
    }

    query = query
        .where(
          'timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(_fromDate!),
        )
        .where(
          'timestamp',
          isLessThanOrEqualTo: Timestamp.fromDate(
            _toDate!.add(const Duration(days: 1)),
          ),
        )
        .orderBy('timestamp', descending: true);

    final snapshot = await query.get();

    if (snapshot.docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data found in the selected range')),
      );
      return;
    }

    final List<QueryDocumentSnapshot> sortedDocs = List.from(snapshot.docs);
    sortedDocs.sort(
      (a, b) =>
          (a['timestamp'] as Timestamp).compareTo(b['timestamp'] as Timestamp),
    );

    var excelFile = excel.Excel.createExcel();
    excel.Sheet sheet = excelFile['Sheet1'];

    List<excel.CellValue> header = [
      excel.TextCellValue('Timestamp'),
      excel.TextCellValue('Device ID'),
      excel.TextCellValue('Device Name'),
      ..._exportSensors.map(
        (key) => excel.TextCellValue(
          widget.chartsConfig.firstWhere((c) => c['key'] == key)['title']
              as String,
        ),
      ),
    ];

    sheet.appendRow(header);

    for (int col = 0; col < header.length; col++) {
      final cell = sheet.cell(
        excel.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0),
      );
      cell.cellStyle = excel.CellStyle(bold: true);
    }

    for (var doc in sortedDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final timestamp = (data['timestamp'] as Timestamp).toDate();
      final deviceId = data['deviceId'] as String? ?? '-';
      final deviceName = widget.availableDevices?[deviceId] ?? 'Unknown';

      List<excel.CellValue> row = [
        excel.TextCellValue(
          DateFormat('dd/MM/yyyy HH:mm:ss').format(timestamp),
        ),
        excel.TextCellValue(deviceId),
        excel.TextCellValue(deviceName),
      ];

      for (var key in _exportSensors) {
        dynamic value;
        switch (key) {
          case 'air_temperature':
            value = data['temperature'];
            break;
          case 'humidity':
            value = data['humidity'];
            break;
          case 'water_temperature':
            value = data['w_temperature'];
            break;
          case 'ph':
            value = data['ph'];
            break;
          case 'tds':
            value = data['tds'];
            break;
          case 'turbidity':
            value = data['turbidity'];
            break;
          default:
            value = null;
        }

        if (value is num) {
          row.add(excel.DoubleCellValue(value.toDouble()));
        } else {
          row.add(excel.TextCellValue(value?.toString() ?? ''));
        }
      }

      sheet.appendRow(row);
    }

    for (int i = 0; i < header.length; i++) {
      sheet.setColumnWidth(i, 20);
    }

    final directory = await getTemporaryDirectory();
    final path =
        '${directory.path}/smartpond_data_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File(path);
    await file.writeAsBytes(excelFile.encode()!);

    await Share.shareXFiles([
      XFile(path),
    ], text: 'SmartPond Sensor Data Export (Excel)');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Excel exported successfully!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasMultipleDevices = (widget.availableDevices?.length ?? 0) > 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        height: MediaQuery.of(context).size.height * 0.9,
        margin: const EdgeInsets.only(top: 60),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Settings & Export Data',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Select Date Range (for Export)',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.grey.shade400,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _fromDate == null || _toDate == null
                                        ? 'No date range selected'
                                        : '${DateFormat('dd/MM/yyyy').format(_fromDate!)} - ${DateFormat('dd/MM/yyyy').format(_toDate!)}',
                                    style: const TextStyle(fontSize: 16),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 3,
                                  children: [
                                    _datePresetButton('Today', () {
                                      final now = DateTime.now();
                                      setState(() {
                                        _fromDate = DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                        );
                                        _toDate = _fromDate;
                                      });
                                    }),
                                    _datePresetButton('Last 7 Days', () {
                                      final now = DateTime.now();
                                      setState(() {
                                        _toDate = DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                        );
                                        _fromDate = _toDate!.subtract(
                                          const Duration(days: 6),
                                        );
                                      });
                                    }),
                                    _datePresetButton('Last 30 Days', () {
                                      final now = DateTime.now();
                                      setState(() {
                                        _toDate = DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                        );
                                        _fromDate = _toDate!.subtract(
                                          const Duration(days: 29),
                                        );
                                      });
                                    }),
                                    _datePresetButton(
                                      'Custom Range',
                                      _showCustomRangePicker,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Card Select Device dengan logic baru
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Select Device',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                DropdownButtonFormField<String?>(
                                  value: _displayDeviceId,
                                  hint: Text(
                                    hasMultipleDevices
                                        ? 'All Accessible Devices'
                                        : 'Select Device',
                                  ),
                                  items: [
                                    // Opsi 'All' hanya muncul jika >1 device
                                    if (hasMultipleDevices)
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('All Accessible Devices'),
                                      ),
                                    ...?widget.availableDevices?.entries.map(
                                      (entry) => DropdownMenuItem<String?>(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _displayDeviceId = val;
                                      _exportDeviceId = val;
                                    });
                                  },
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Sensors to Display & Export',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...widget.chartsConfig.map((config) {
                                  final key = config['key'] as String;
                                  return CheckboxListTile(
                                    title: Row(
                                      children: [
                                        Icon(
                                          config['icon'],
                                          color: config['color'],
                                          size: 24,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            config['title'],
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    value: _displaySensors.contains(key),
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _displaySensors.add(key);
                                          _exportSensors.add(key);
                                        } else {
                                          _displaySensors.remove(key);
                                          _exportSensors.remove(key);
                                        }
                                      });
                                    },
                                    activeColor: Colors.blue.shade600,
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),

                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context, {
                                'sensors': _displaySensors,
                                'deviceId': _displayDeviceId,
                              });
                            },
                            icon: const Icon(Icons.check_circle),
                            label: const Text(
                              'Apply to Display',
                              style: TextStyle(fontSize: 16),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade600,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<String>(
                                value: _selectedExportFormat,
                                decoration: InputDecoration(
                                  labelText: 'Export Format',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 16,
                                  ),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'CSV',
                                    child: Text('CSV File'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'PDF',
                                    child: Text('PDF Report'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Excel',
                                    child: Text('Excel File (.xlsx)'),
                                  ),
                                ],
                                onChanged: (val) => setState(
                                  () => _selectedExportFormat = val!,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: SizedBox(
                                height: 56,
                                child: ElevatedButton.icon(
                                  onPressed: _isExporting
                                      ? null
                                      : _performExport,
                                  icon: _isExporting
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(
                                          _selectedExportFormat == 'CSV'
                                              ? Icons.download
                                              : _selectedExportFormat == 'PDF'
                                              ? Icons.picture_as_pdf
                                              : Icons.table_chart,
                                        ),
                                  label: Text(
                                    _isExporting ? 'Exporting...' : 'Export',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        _selectedExportFormat == 'CSV'
                                        ? Colors.blue.shade600
                                        : _selectedExportFormat == 'PDF'
                                        ? Colors.red.shade600
                                        : Colors.green.shade600,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            if (_isExporting)
              Container(
                color: Colors.black.withOpacity(0.6),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 4,
                      ),
                      SizedBox(height: 20),
                      Text(
                        'Exporting data...\nPlease wait',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
