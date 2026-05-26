// screens/dashboard_screen.dart

import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:intl/intl.dart';

import '../services/firebase_services.dart';

class DashboardScreen extends StatefulWidget {
  final void Function(BuildContext context) onNavigateToAlerts;
  final void Function(String deviceId) onNavigateToHistory;

  const DashboardScreen({
    super.key,
    required this.onNavigateToAlerts,
    required this.onNavigateToHistory,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? _selectedDeviceId;

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(seconds: 1));
  }

  void _goToAlertsUnread() {
    widget.onNavigateToAlerts(context);
  }

  Stream<int> _getUnreadCountStream() {
    return FirebaseServices.getAccessibleAlertsStream(
      unreadOnly: true,
      limit: 200,
    ).map((snapshot) => snapshot.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseServices.getAccessibleDevicesStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return RefreshIndicator(
                onRefresh: _onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height:
                        MediaQuery.of(context).size.height -
                        kToolbarHeight -
                        50,
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.device_hub, size: 80, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'No devices assigned',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Contact admin to assign a device to your account.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            final accessibleDevices = snapshot.data!.docs;

            if (_selectedDeviceId == null ||
                !accessibleDevices.any((doc) => doc.id == _selectedDeviceId)) {
              _selectedDeviceId = accessibleDevices.isNotEmpty
                  ? accessibleDevices.first.id
                  : null;
            }

            if (_selectedDeviceId == null) {
              return const Center(
                child: Text(
                  'No accessible device available',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
              );
            }

            final selectedDoc = accessibleDevices.firstWhere(
              (doc) => doc.id == _selectedDeviceId,
            );
            final data = selectedDoc.data() as Map<String, dynamic>;

            final deviceName = data['name'] as String? ?? 'Smart Pond';
            final temperature = (data['temperature'] as num?)?.toDouble();
            final wTemperature = (data['w_temperature'] as num?)?.toDouble();
            final humidity = (data['humidity'] as num?)?.toDouble();
            final ph = (data['ph'] as num?)?.toDouble();
            final tds = (data['tds'] as num?)?.toDouble();
            final turbidity = (data['turbidity'] as num?)?.toDouble();
            final updatedAt = (data['updatedAt'] as Timestamp?)?.toDate();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Row(
                    children: [
                      StreamBuilder<int>(
                        stream: _getUnreadCountStream(),
                        builder: (context, snapshot) {
                          final unreadCount = snapshot.data ?? 0;
                          return Stack(
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.notifications,
                                  size: 32,
                                  color: unreadCount > 0
                                      ? Colors.orange.shade700
                                      : Colors.blue,
                                ),
                                onPressed: _goToAlertsUnread,
                                tooltip: 'Alerts ($unreadCount unread)',
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  right: 6,
                                  top: 6,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 20,
                                      minHeight: 20,
                                    ),
                                    child: Text(
                                      unreadCount > 99
                                          ? '99+'
                                          : unreadCount.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            deviceName,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.visible,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DropdownButton<String>(
                        value: _selectedDeviceId,
                        icon: const Icon(
                          Icons.arrow_drop_down,
                          color: Colors.blue,
                        ),
                        underline: const SizedBox(),
                        onChanged: (newValue) {
                          if (newValue != null) {
                            setState(() => _selectedDeviceId = newValue);
                          }
                        },
                        items: accessibleDevices.map<DropdownMenuItem<String>>((
                          doc,
                        ) {
                          final docData = doc.data() as Map<String, dynamic>;
                          final name =
                              docData['name'] as String? ?? 'Device ${doc.id}';
                          return DropdownMenuItem<String>(
                            value: doc.id,
                            child: Text(
                              name,
                              style: const TextStyle(fontSize: 16),
                            ),
                          );
                        }).toList(),
                      ),
                      if (updatedAt != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            'Updated ${DateFormat('HH:mm').format(updatedAt)}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: CustomScrollView(
                      physics: const ClampingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                            child: _buildLargeDualWidget(temperature, humidity),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          sliver: SliverMasonryGrid(
                            gridDelegate:
                                const SliverSimpleGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                ),
                            mainAxisSpacing: 20,
                            crossAxisSpacing: 20,
                            delegate: SliverChildListDelegate([
                              _buildPHStyledCard(
                                label: 'pH',
                                subLabel: 'pH Level',
                                value: ph,
                                accent: Colors.blue.shade100,
                                icon: Icons.science,
                              ),
                              _buildMiniBarChartWidget(
                                label: 'pH Trend',
                                currentValue: ph,
                                accent: Colors.blue.shade100,
                                fieldName: 'ph',
                                barColor: Colors.green.shade600,
                                minY: 0.0,
                                maxY: 14.0,
                              ),
                              _buildGaugeCard(
                                label: 'Water Temperature',
                                subLabel: 'Water Temp',
                                value: wTemperature,
                                unit: '°C',
                                accent: Colors.cyan.shade100,
                                icon: Icons.thermostat,
                              ),
                              _buildSparklineTDSWidget(
                                label: 'TDS',
                                subLabel: 'Dissolved Solids',
                                currentValue: tds,
                                accent: Colors.green.shade100,
                                icon: Icons.grain,
                              ),
                            ]),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                            child: _buildTurbidityLargeWidget(turbidity),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child, required Color accent}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: accent.withOpacity(0.6),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    );
  }

  Widget _buildLargeDualWidget(double? temp, double? hum) {
    return _buildGlassCard(
      accent: Colors.teal.shade50,
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.thermostat, color: Colors.redAccent),
              SizedBox(width: 8),
              Text(
                'Air Temperature',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Spacer(),
              Icon(Icons.water_drop, color: Colors.blueAccent),
              SizedBox(width: 8),
              Text(
                'Humidity',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      temp != null ? '${temp.toStringAsFixed(1)}°C' : '-',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                    const Text(
                      'Air Temp',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      hum != null ? '${hum.toStringAsFixed(1)}%' : '-',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueAccent,
                      ),
                    ),
                    const Text(
                      'Humidity',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPHStyledCard({
    required String label,
    required String subLabel,
    required double? value,
    required Color accent,
    required IconData icon,
  }) {
    final safeValue = value?.clamp(0.0, 14.0) ?? 7.0;
    final iconColor = _getIconColor(accent);

    String statusText;
    Color statusColor;
    if (safeValue >= 6.5 && safeValue <= 8.5) {
      statusText = 'Optimal';
      statusColor = Colors.green.shade700;
    } else if (safeValue >= 6.0 && safeValue <= 9.0) {
      statusText = 'Acceptable';
      statusColor = Colors.orange.shade700;
    } else {
      statusText = 'Poor';
      statusColor = Colors.red.shade700;
    }

    return _buildGlassCard(
      accent: accent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 40, color: iconColor),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            safeValue.toStringAsFixed(1),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Color.fromARGB(255, 21, 101, 192),
            ),
          ),
          const Text('pH', style: TextStyle(fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: statusColor.withOpacity(0.5)),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            subLabel,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildGaugeCard({
    required String label,
    required String subLabel,
    required double? value,
    required String unit,
    required Color accent,
    required IconData icon,
  }) {
    final safeValue = value ?? 25.0;
    final progress = (safeValue.clamp(0.0, 50.0) / 50.0).clamp(0.0, 1.0);
    final iconColor = _getIconColor(accent);

    return _buildGlassCard(
      accent: accent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 25, color: iconColor),
          const SizedBox(height: 16),
          Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 110,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 110,
                  height: 110,
                  child: CircularProgressIndicator(
                    value: 1.0,
                    strokeWidth: 14,
                    backgroundColor: Colors.grey.withOpacity(0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.transparent,
                    ),
                  ),
                ),
                SizedBox(
                  width: 110,
                  height: 110,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 14,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.cyan.shade600,
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        safeValue.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Color.fromARGB(255, 1, 148, 161),
                        ),
                      ),
                      Text(
                        unit,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            subLabel,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSparklineTDSWidget({
    required String label,
    required String subLabel,
    required double? currentValue,
    required Color accent,
    required IconData icon,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseServices.historyCollection
          .where('deviceId', isEqualTo: _selectedDeviceId)
          .orderBy('timestamp', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        List<FlSpot> spots = [];
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          final values = snapshot.data!.docs
              .map((doc) => (doc['tds'] as num?)?.toDouble() ?? 0.0)
              .toList()
              .reversed
              .toList();
          spots = values
              .asMap()
              .entries
              .map((e) => FlSpot(e.key.toDouble(), e.value))
              .toList();
        }
        if (spots.isEmpty) {
          spots = List.generate(
            10,
            (i) => FlSpot(i.toDouble(), currentValue ?? 500),
          );
        }

        final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
        final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);

        final iconColor = _getIconColor(accent);

        return _buildGlassCard(
          accent: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 32, color: iconColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          subLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                currentValue != null
                    ? '${currentValue.toStringAsFixed(0)} ppm'
                    : '-',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 60,
                child: LineChart(
                  LineChartData(
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        color: Colors.green.shade700,
                        barWidth: 2,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Colors.green.shade100.withOpacity(0.4),
                        ),
                      ),
                    ],
                    minY: minY * 0.95,
                    maxY: maxY * 1.05,
                    titlesData: const FlTitlesData(show: false),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniBarChartWidget({
    required String label,
    required double? currentValue,
    required Color accent,
    required String fieldName,
    required Color barColor,
    required double minY,
    required double maxY,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseServices.historyCollection
          .where('deviceId', isEqualTo: _selectedDeviceId)
          .orderBy('timestamp', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        List<FlSpot> spots = [];
        List<DateTime> times = [];

        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          final docs = snapshot.data!.docs;

          final values = docs
              .map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final raw =
                    (data[fieldName] as num?)?.toDouble() ??
                    currentValue ??
                    7.0;
                return raw.clamp(0.0, 14.0);
              })
              .toList()
              .reversed
              .toList();

          final timestamps = docs
              .map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return (data['timestamp'] as Timestamp?)?.toDate() ??
                    DateTime.now();
              })
              .toList()
              .reversed
              .toList();

          spots = values
              .asMap()
              .entries
              .map((e) => FlSpot(e.key.toDouble(), e.value))
              .toList();
          times = timestamps;
        }

        if (spots.isEmpty) {
          final fallback = (currentValue ?? 7.0).clamp(0.0, 14.0);
          spots = List.generate(10, (i) => FlSpot(i.toDouble(), fallback));
          times = List.generate(10, (_) => DateTime.now());
        }

        Widget bottomTitleWidgets(double value, TitleMeta meta) {
          final index = value.toInt();
          if (index < 0 || index >= times.length) return const Text('');
          return Text(
            DateFormat('HH:mm').format(times[index]),
            style: const TextStyle(fontSize: 8, color: Colors.grey),
          );
        }

        return _buildGlassCard(
          accent: accent,
          child: InkWell(
            onTap: () {
              if (_selectedDeviceId != null) {
                widget.onNavigateToHistory(_selectedDeviceId!);
              }
            },
            borderRadius: BorderRadius.circular(32),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: LineChart(
                      LineChartData(
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            color: barColor,
                            barWidth: 2,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: barColor.withOpacity(0.3),
                            ),
                          ),
                        ],
                        minY: 0.0,
                        maxY: 14.0,
                        titlesData: FlTitlesData(
                          show: true,
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 28,
                              getTitlesWidget: bottomTitleWidgets,
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 40,
                              getTitlesWidget: (value, meta) => Text(
                                value.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 2.0,
                          getDrawingHorizontalLine: (value) => FlLine(
                            color: Colors.grey.withOpacity(0.2),
                            strokeWidth: 1,
                          ),
                        ),
                        lineTouchData: LineTouchData(
                          enabled: true,
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (touchedSpot) =>
                                Colors.blueGrey.withOpacity(0.9),
                            getTooltipItems: (List<LineBarSpot> touchedSpots) {
                              return touchedSpots.map((
                                LineBarSpot touchedSpot,
                              ) {
                                final index = touchedSpot.x.toInt();
                                if (index >= times.length) return null;
                                final date = DateFormat(
                                  'dd MMM HH:mm',
                                ).format(times[index]);
                                return LineTooltipItem(
                                  '${touchedSpot.y.toStringAsFixed(2)}\n$date',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                );
                              }).toList();
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Details →',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTurbidityLargeWidget(double? turbidity) {
    final safeValue = turbidity ?? 0.0;
    const double maxNTU = 50.0;
    final double progress = (safeValue / maxNTU).clamp(0.0, 1.0);

    String statusText;
    Color statusColor;
    Color progressColor;

    if (safeValue < 5) {
      statusText = 'Very Clear';
      statusColor = Colors.blue.shade600;
      progressColor = Colors.blue.shade400;
    } else if (safeValue < 20) {
      statusText = 'Moderate';
      statusColor = Colors.orange.shade600;
      progressColor = Colors.orange.shade400;
    } else {
      statusText = 'Cloudy';
      statusColor = Colors.red.shade600;
      progressColor = Colors.red.shade400;
    }

    return _buildGlassCard(
      accent: Colors.purple.shade50,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.waves, color: Colors.purpleAccent, size: 40),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Turbidity',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Water Clarity',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withOpacity(0.4)),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: Column(
              children: [
                Text(
                  safeValue.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.bold,
                    color: Colors.purpleAccent,
                  ),
                ),
                Text(
                  'NTU',
                  style: TextStyle(fontSize: 24, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Clarity Level',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                  ),
                  Text(
                    '${safeValue.toStringAsFixed(1)} / $maxNTU NTU',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    Container(
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: progress,
                      child: Container(
                        height: 28,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              progressColor.withOpacity(0.8),
                              progressColor,
                              progressColor.withOpacity(0.9),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: progressColor.withOpacity(0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: progress,
                      child: Container(
                        height: 28,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: progressColor.withOpacity(0.6),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Color _getIconColor(Color accent) {
    if (accent == Colors.blue.shade100) return Colors.blue.shade700;
    if (accent == Colors.cyan.shade100) return Colors.cyan.shade700;
    if (accent == Colors.green.shade100) return Colors.green.shade700;
    if (accent == Colors.purple.shade100) return Colors.purple.shade700;
    return Colors.teal.shade700;
  }
}
