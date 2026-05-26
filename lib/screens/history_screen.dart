import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';

import '../services/firebase_services.dart';
import '../widgets/export_dialog.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  static String? selectedDeviceId;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SensorDataPoint> _dataPoints = [];

  List<String> _selectedSensors = [
    'air_temperature',
    'humidity',
    'water_temperature',
    'ph',
    'tds',
    'turbidity',
  ];

  final List<GlobalKey> _chartKeys = List.generate(6, (_) => GlobalKey());

  final List<Map<String, dynamic>> chartsConfig = [
    {
      'title': 'Air Temperature (°C)',
      'icon': Icons.thermostat,
      'color': Colors.red,
      'spotsFn': (SensorDataPoint p) => p.temperature,
      'minY': 0.0,
      'maxY': 50.0,
      'key': 'air_temperature',
    },
    {
      'title': 'Humidity (%)',
      'icon': Icons.water_drop,
      'color': Colors.blue,
      'spotsFn': (SensorDataPoint p) => p.humidity,
      'minY': 0.0,
      'maxY': 100.0,
      'key': 'humidity',
    },
    {
      'title': 'Water Temperature (°C)',
      'icon': Icons.hot_tub,
      'color': Colors.orange,
      'spotsFn': (SensorDataPoint p) => p.wTemperature,
      'minY': 0.0,
      'maxY': 50.0,
      'key': 'water_temperature',
    },
    {
      'title': 'pH',
      'icon': Icons.science,
      'color': Colors.green,
      'spotsFn': (SensorDataPoint p) => p.ph,
      'minY': 0.0,
      'maxY': 14.0,
      'key': 'ph',
    },
    {
      'title': 'TDS (ppm)',
      'icon': Icons.grain,
      'color': Colors.purple,
      'spotsFn': (SensorDataPoint p) => p.tds,
      'minY': 0.0,
      'maxY': 2000.0,
      'key': 'tds',
    },
    {
      'title': 'Turbidity (NTU)',
      'icon': Icons.opacity,
      'color': Colors.amber,
      'spotsFn': (SensorDataPoint p) => p.turbidity,
      'minY': 0.0,
      'maxY': 100.0,
      'key': 'turbidity',
    },
  ];

  String? _selectedDeviceId;
  Map<String, String> _accessibleDevices = {};

  Widget _bottomTitleWidgets(double value, TitleMeta meta) {
    if (_dataPoints.isEmpty ||
        value.toInt() >= _dataPoints.length ||
        value.toInt() < 0) {
      return const Text('');
    }

    final date = _dataPoints[value.toInt()].time;
    final text = DateFormat('HH:mm').format(date);

    return SideTitleWidget(
      meta: meta, // ← required di versi fl_chart terbaru
      child: Text(text, style: const TextStyle(fontSize: 10)),
    );
  }

  Future<List<Uint8List>> _captureCharts() async {
    await Future.delayed(const Duration(milliseconds: 500));

    List<Uint8List> images = [];
    for (int i = 0; i < _chartKeys.length; i++) {
      final key = _chartKeys[i];
      if (key.currentContext == null) {
        images.add(Uint8List(0));
        continue;
      }
      try {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.5);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        images.add(byteData!.buffer.asUint8List());
      } catch (e) {
        debugPrint('Failed to capture chart $i: $e');
        images.add(Uint8List(0));
      }
    }
    return images;
  }

  Future<void> _openSettingsAndExport() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Preparing charts...', style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );

    final chartImages = await _captureCharts();

    if (!mounted) return;
    Navigator.pop(context);

    final result = await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ExportDialog(
        deviceId: _selectedDeviceId,
        chartImages: chartImages,
        chartsConfig: chartsConfig,
        currentSelectedSensors: _selectedSensors,
        currentSelectedDeviceId: _selectedDeviceId,
        availableDevices: _accessibleDevices,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedSensors = List<String>.from(result['sensors'] as List);
        _selectedDeviceId = result['deviceId'] as String?;
        HistoryScreen.selectedDeviceId = _selectedDeviceId;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    FirebaseServices.getAccessibleDevicesStream().first.then((snapshot) {
      if (!mounted) return;

      final Map<String, String> devicesMap = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final id = doc.id;
        final name = data['name'] as String? ?? 'Device $id';
        devicesMap[id] = name;
      }

      setState(() {
        _accessibleDevices = devicesMap;

        if (_selectedDeviceId == null && devicesMap.isNotEmpty) {
          _selectedDeviceId = devicesMap.keys.first;
          HistoryScreen.selectedDeviceId = _selectedDeviceId;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _selectedDeviceId == null
              ? FirebaseServices.historyCollection
                    .orderBy('timestamp', descending: true)
                    .limit(100)
                    .snapshots()
              : FirebaseServices.historyCollection
                    .where('deviceId', isEqualTo: _selectedDeviceId)
                    .orderBy('timestamp', descending: true)
                    .limit(100)
                    .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bar_chart, size: 80, color: Colors.grey),
                    SizedBox(height: 16),
                    Text(
                      'No data yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Sensor data will appear here',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              );
            }

            final newDataPoints = snapshot.data!.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final ts =
                  (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
              return SensorDataPoint(
                time: ts,
                temperature: (data['temperature'] as num?)?.toDouble(),
                humidity: (data['humidity'] as num?)?.toDouble(),
                wTemperature: (data['w_temperature'] as num?)?.toDouble(),
                ph: (data['ph'] as num?)?.toDouble(),
                tds: (data['tds'] as num?)?.toDouble(),
                turbidity: (data['turbidity'] as num?)?.toDouble(),
              );
            }).toList()..sort((a, b) => a.time.compareTo(b.time));

            _dataPoints = newDataPoints;

            final visibleConfigs = chartsConfig
                .where((config) => _selectedSensors.contains(config['key']))
                .toList();

            if (visibleConfigs.isEmpty) {
              return const Center(
                child: Text(
                  'No sensors selected',
                  style: TextStyle(fontSize: 16),
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: visibleConfigs.asMap().entries.map((entry) {
                  final config = entry.value;
                  final originalIndex = chartsConfig.indexWhere(
                    (c) => c['key'] == config['key'],
                  );

                  final spots = _dataPoints
                      .asMap()
                      .entries
                      .where((e) => config['spotsFn'](e.value) != null)
                      .map((e) {
                        final rawValue = config['spotsFn'](e.value) as double;
                        final clampedValue = rawValue.clamp(
                          config['minY'] as double,
                          config['maxY'] as double,
                        );
                        return FlSpot(e.key.toDouble(), clampedValue);
                      })
                      .toList();

                  return Card(
                    elevation: 4,
                    shadowColor: Colors.black.withOpacity(0.1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                config['icon'],
                                color: config['color'],
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                config['title'],
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          RepaintBoundary(
                            key: _chartKeys[originalIndex],
                            child: SizedBox(
                              height: 240,
                              child: spots.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'No data',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    )
                                  : LineChart(
                                      LineChartData(
                                        clipData: const FlClipData.all(),
                                        lineTouchData: LineTouchData(
                                          touchTooltipData: LineTouchTooltipData(
                                            getTooltipColor: (touchedSpot) =>
                                                Colors.blueGrey.withOpacity(
                                                  0.9,
                                                ),
                                            getTooltipItems: (touchedSpots) =>
                                                touchedSpots.map((spot) {
                                                  final date =
                                                      DateFormat(
                                                        'dd MMM HH:mm',
                                                      ).format(
                                                        _dataPoints[spot.x
                                                                .toInt()]
                                                            .time,
                                                      );
                                                  return LineTooltipItem(
                                                    '${spot.y.toStringAsFixed(1)}\n$date',
                                                    const TextStyle(
                                                      color: Colors.white,
                                                    ),
                                                  );
                                                }).toList(),
                                          ),
                                        ),
                                        gridData: const FlGridData(show: true),
                                        titlesData: FlTitlesData(
                                          bottomTitles: AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 32,
                                              getTitlesWidget:
                                                  _bottomTitleWidgets,
                                            ),
                                          ),
                                          leftTitles: const AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: true,
                                              reservedSize: 40,
                                            ),
                                          ),
                                          topTitles: const AxisTitles(
                                            sideTitles: SideTitles(
                                              showTitles: false,
                                            ),
                                          ),
                                        ),
                                        borderData: FlBorderData(show: true),
                                        minX: 0,
                                        maxX: spots.isEmpty
                                            ? 0
                                            : (spots.length - 1).toDouble(),
                                        minY: config['minY'],
                                        maxY: config['maxY'],
                                        lineBarsData: [
                                          LineChartBarData(
                                            spots: spots,
                                            isCurved: true,
                                            color: config['color'],
                                            barWidth: 3,
                                            dotData: FlDotData(
                                              show: _dataPoints.length < 30,
                                            ),
                                            belowBarData: BarAreaData(
                                              show: true,
                                              color: (config['color'] as Color)
                                                  .withOpacity(0.2),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openSettingsAndExport,
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        tooltip: 'Settings & Export',
        child: const Icon(Icons.settings),
      ),
    );
  }
}

class SensorDataPoint {
  final DateTime time;
  final double? temperature;
  final double? humidity;
  final double? wTemperature;
  final double? ph;
  final double? tds;
  final double? turbidity;

  SensorDataPoint({
    required this.time,
    this.temperature,
    this.humidity,
    this.wTemperature,
    this.ph,
    this.tds,
    this.turbidity,
  });
}
