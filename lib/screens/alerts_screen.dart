import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/firebase_services.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen>
    with SingleTickerProviderStateMixin {
  bool _isSelectionMode = false;
  final Set<String> _selectedAlertIds = <String>{};
  bool _isDeleting = false;
  late TabController _tabController;

  final ValueNotifier<int> _alertUpdateNotifier = ValueNotifier<int>(0);
  StreamSubscription<QuerySnapshot>? _alertChangeListener;

  bool _isAdmin = false;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _tabController.addListener(() {
      if (mounted && _tabController.indexIsChanging) {
        setState(() {});
      }
    });

    _setupNewAlertListener();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _isLoadingRole = false;
        _isAdmin = false;
      });
      return;
    }

    try {
      final userDoc = await FirebaseServices.usersCollection.doc(uid).get();
      final role =
          (userDoc.data() as Map<String, dynamic>?)?['role'] as String?;
      setState(() {
        _isAdmin = role == 'admin';
        _isLoadingRole = false;
      });
    } catch (e) {
      if (kDebugMode) print('Error checking role: $e');
      setState(() {
        _isLoadingRole = false;
        _isAdmin = false;
      });
    }
  }

  void _setupNewAlertListener() {
    _alertChangeListener =
        FirebaseServices.getAccessibleAlertsStream(
          unreadOnly: false,
          limit: 1,
        ).listen((snapshot) {
          if (snapshot.docChanges.isNotEmpty && mounted) {
            _alertUpdateNotifier.value++;
            if (kDebugMode) {
              print('New alert detected → UI refresh triggered');
            }
          }
        });
  }

  @override
  void dispose() {
    _alertChangeListener?.cancel();
    _alertUpdateNotifier.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openThresholdSettings() async {
    final success = await showModalBottomSheet<bool?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ThresholdSettingsBottomSheet(),
    );

    if (success == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Threshold settings saved successfully!')),
      );
    }
  }

  Future<void> _deleteSelectedAlerts() async {
    if (_selectedAlertIds.isEmpty || _isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning, color: Colors.orange),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Delete Selected Alerts?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'You are about to permanently delete ${_selectedAlertIds.length} alerts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final id in _selectedAlertIds) {
        batch.delete(FirebaseServices.alertsCollection.doc(id));
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_selectedAlertIds.length} alerts deleted'),
            backgroundColor: Colors.green.shade700,
          ),
        );
        setState(() {
          _isSelectionMode = false;
          _selectedAlertIds.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Stream<int> _getUnreadCountStream() {
    return FirebaseServices.getAccessibleAlertsStream(
      unreadOnly: true,
      limit: 200,
    ).map((snapshot) => snapshot.docs.length);
  }

  Stream<QuerySnapshot> _getAlertsStream({required bool unreadOnly}) {
    return FirebaseServices.getAccessibleAlertsStream(
      unreadOnly: unreadOnly,
      limit: 200,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: _isLoadingRole
            ? const Center(child: CircularProgressIndicator())
            : ValueListenableBuilder<int>(
                valueListenable: _alertUpdateNotifier,
                builder: (context, _, __) {
                  return Column(
                    children: [
                      TabBar(
                        controller: _tabController,
                        labelColor: Colors.blue.shade700,
                        unselectedLabelColor: Colors.grey.shade600,
                        indicatorColor: Colors.blue.shade700,
                        tabs: [
                          Tab(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Unread'),
                                const SizedBox(width: 8),
                                _buildUnreadBadge(unreadOnly: true),
                              ],
                            ),
                          ),
                          const Tab(text: 'All'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildAlertList(unreadOnly: true),
                            _buildAlertList(unreadOnly: false),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _buildMainFloatingActionButton(),
          const SizedBox(height: 16),
          if (_isAdmin && !_isLoadingRole)
            FloatingActionButton(
              heroTag: 'settings_fab',
              onPressed: _openThresholdSettings,
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
              tooltip: 'Threshold Settings (Admin)',
              child: const Icon(Icons.settings),
            ),
        ],
      ),
    );
  }

  Widget _buildUnreadBadge({required bool unreadOnly}) {
    return StreamBuilder<QuerySnapshot>(
      stream: _getAlertsStream(unreadOnly: unreadOnly),
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        if (count == 0) return const SizedBox.shrink();

        return Container(
          padding: const EdgeInsets.all(5),
          decoration: const BoxDecoration(
            color: Colors.red,
            shape: BoxShape.circle,
          ),
          child: Text(
            count.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainFloatingActionButton() {
    return StreamBuilder<int>(
      stream: _getUnreadCountStream(),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return Stack(
          children: [
            FloatingActionButton(
              heroTag: 'action_fab',
              onPressed: _isDeleting
                  ? null
                  : () {
                      if (_isSelectionMode) {
                        _deleteSelectedAlerts();
                      } else {
                        _tabController.animateTo(0);
                      }
                    },
              backgroundColor: _isSelectionMode
                  ? Colors.red.shade700
                  : Colors.orange.shade700,
              foregroundColor: Colors.white,
              child: _isDeleting && _isSelectionMode
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                    )
                  : Icon(_isSelectionMode ? Icons.delete : Icons.notifications),
            ),

            if (unreadCount > 0 && !_isSelectionMode)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : unreadCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAlertList({required bool unreadOnly}) {
    return StreamBuilder<QuerySnapshot>(
      stream: _getAlertsStream(unreadOnly: unreadOnly),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          if (kDebugMode) print('Alerts stream error: ${snapshot.error}');
          return Center(child: Text('Error loading alerts\n${snapshot.error}'));
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.notifications_off_outlined,
                  size: 80,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  unreadOnly ? 'No unread alerts' : 'No alerts yet',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'All clear!',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          );
        }

        return Stack(
          children: [
            ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data() as Map<String, dynamic>;
                final alertId = doc.id;

                final message = data['message'] as String? ?? 'Unknown alert';
                final deviceName =
                    data['deviceName'] as String? ?? 'Unknown Device';
                final ts = (data['timestamp'] as Timestamp?)?.toDate();
                final read = data['read'] as bool? ?? false;
                final isSelected = _selectedAlertIds.contains(alertId);

                Color severityColor = Colors.orange;
                if (data['severity'] == 'critical')
                  severityColor = Colors.red.shade700;
                if (data['severity'] == 'info')
                  severityColor = Colors.blue.shade600;

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: read ? 1 : 3,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: _isAdmin && _isSelectionMode
                        ? Checkbox(
                            value: isSelected,
                            activeColor: Colors.blue.shade700,
                            onChanged: (val) {
                              setState(() {
                                if (val == true) {
                                  _selectedAlertIds.add(alertId);
                                } else {
                                  _selectedAlertIds.remove(alertId);
                                  if (_selectedAlertIds.isEmpty) {
                                    _isSelectionMode = false;
                                  }
                                }
                              });
                            },
                          )
                        : Container(
                            width: 12,
                            height: 40,
                            decoration: BoxDecoration(
                              color: severityColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                    title: Text(
                      message,
                      style: TextStyle(
                        fontWeight: read ? FontWeight.normal : FontWeight.w600,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (deviceName.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              deviceName,
                              style: TextStyle(color: Colors.blue.shade700),
                            ),
                          ),
                        if (ts != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              DateFormat('dd MMM yyyy • HH:mm').format(ts),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    trailing: !read
                        ? const Icon(Icons.circle, color: Colors.red, size: 12)
                        : null,
                    onTap: () async {
                      if (!read) {
                        try {
                          await FirebaseServices.alertsCollection
                              .doc(alertId)
                              .update({'read': true});

                          // Delay kecil untuk sync Firestore, lalu refresh UI
                          await Future.delayed(
                            const Duration(milliseconds: 300),
                          );
                          _alertUpdateNotifier.value++; // Force rebuild
                        } catch (e) {
                          if (kDebugMode) print('Gagal mark as read: $e');
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal menandai sudah dibaca'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      }
                    },
                    onLongPress: _isAdmin
                        ? () {
                            setState(() {
                              _isSelectionMode = true;
                              _selectedAlertIds.add(alertId);
                            });
                          }
                        : null,
                  ),
                );
              },
            ),

            if (_isSelectionMode && _isAdmin)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Material(
                  elevation: 4,
                  color: Colors.blue.shade700,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () {
                              setState(() {
                                _isSelectionMode = false;
                                _selectedAlertIds.clear();
                              });
                            },
                          ),
                          Text(
                            '${_selectedAlertIds.length} selected',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                if (_selectedAlertIds.length == docs.length) {
                                  _selectedAlertIds.clear();
                                  _isSelectionMode = false;
                                } else {
                                  _selectedAlertIds.clear();
                                  _selectedAlertIds.addAll(
                                    docs.map((d) => d.id),
                                  );
                                }
                              });
                            },
                            child: Text(
                              _selectedAlertIds.length == docs.length
                                  ? 'Deselect All'
                                  : 'Select All',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ... (kode ThresholdSettingsBottomSheet kamu yang lama tetap tidak berubah)
class ThresholdSettingsBottomSheet extends StatefulWidget {
  const ThresholdSettingsBottomSheet({super.key});

  @override
  State<ThresholdSettingsBottomSheet> createState() =>
      _ThresholdSettingsBottomSheetState();
}

class _ThresholdSettingsBottomSheetState
    extends State<ThresholdSettingsBottomSheet> {
  final _formKey = GlobalKey<FormState>();

  final _minTempCtrl = TextEditingController();
  final _maxTempCtrl = TextEditingController();
  final _minWaterTempCtrl = TextEditingController();
  final _maxWaterTempCtrl = TextEditingController();
  final _minHumCtrl = TextEditingController();
  final _maxHumCtrl = TextEditingController();
  final _minPhCtrl = TextEditingController();
  final _maxPhCtrl = TextEditingController();
  final _minTdsCtrl = TextEditingController();
  final _maxTdsCtrl = TextEditingController();
  final _minTurbCtrl = TextEditingController();
  final _maxTurbCtrl = TextEditingController();

  String _selectedUnit = 'Minutes';
  double _cooldownValue = 5.0;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadInitialValues();
  }

  Future<void> _loadInitialValues() async {
    try {
      final snap = await FirebaseServices.thresholdSettingsDoc.get();
      final data = snap.data() as Map<String, dynamic>? ?? {};

      _minTempCtrl.text = data['minTemperature']?.toString() ?? '';
      _maxTempCtrl.text = data['maxTemperature']?.toString() ?? '';
      _minWaterTempCtrl.text = data['minWaterTemperature']?.toString() ?? '';
      _maxWaterTempCtrl.text = data['maxWaterTemperature']?.toString() ?? '';
      _minHumCtrl.text = data['minHumidity']?.toString() ?? '';
      _maxHumCtrl.text = data['maxHumidity']?.toString() ?? '';
      _minPhCtrl.text = data['minPh']?.toString() ?? '';
      _maxPhCtrl.text = data['maxPh']?.toString() ?? '';
      _minTdsCtrl.text = data['minTds']?.toString() ?? '';
      _maxTdsCtrl.text = data['maxTds']?.toString() ?? '';
      _minTurbCtrl.text = data['minTurbidity']?.toString() ?? '';
      _maxTurbCtrl.text = data['maxTurbidity']?.toString() ?? '';

      final savedSeconds = data['alertCooldownSeconds'] as num?;
      if (savedSeconds != null && savedSeconds > 0) {
        _selectedUnit = 'Seconds';
        _cooldownValue = savedSeconds.toDouble();
      } else {
        final savedMinutes = data['alertCooldownMinutes'] as num?;
        _selectedUnit = 'Minutes';
        _cooldownValue = savedMinutes?.toDouble() ?? 5.0;
      }

      if (mounted) setState(() {});
    } catch (e) {
      if (kDebugMode) print('Failed to load threshold: $e');
    }
  }

  @override
  void dispose() {
    _minTempCtrl.dispose();
    _maxTempCtrl.dispose();
    _minWaterTempCtrl.dispose();
    _maxWaterTempCtrl.dispose();
    _minHumCtrl.dispose();
    _maxHumCtrl.dispose();
    _minPhCtrl.dispose();
    _maxPhCtrl.dispose();
    _minTdsCtrl.dispose();
    _maxTdsCtrl.dispose();
    _minTurbCtrl.dispose();
    _maxTurbCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final double minutesValue = _selectedUnit == 'Seconds'
        ? _cooldownValue / 60.0
        : _cooldownValue;

    final int secondsValue = _selectedUnit == 'Seconds'
        ? _cooldownValue.toInt()
        : 0;

    final updates = {
      'minTemperature': double.tryParse(_minTempCtrl.text),
      'maxTemperature': double.tryParse(_maxTempCtrl.text),
      'minWaterTemperature': double.tryParse(_minWaterTempCtrl.text),
      'maxWaterTemperature': double.tryParse(_maxWaterTempCtrl.text),
      'minHumidity': double.tryParse(_minHumCtrl.text),
      'maxHumidity': double.tryParse(_maxHumCtrl.text),
      'minPh': double.tryParse(_minPhCtrl.text),
      'maxPh': double.tryParse(_maxPhCtrl.text),
      'minTds': double.tryParse(_minTdsCtrl.text),
      'maxTds': double.tryParse(_maxTdsCtrl.text),
      'minTurbidity': double.tryParse(_minTurbCtrl.text),
      'maxTurbidity': double.tryParse(_maxTurbCtrl.text),
      'alertCooldownMinutes': minutesValue,
      'alertCooldownSeconds': secondsValue,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await FirebaseServices.thresholdSettingsDoc.set(
        updates,
        SetOptions(merge: true),
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _validateRange(
    String? minStr,
    String? maxStr, {
    double? minAllowed = 0.0,
    double? maxAllowed,
    bool allowNegative = false,
  }) {
    final min = double.tryParse(minStr ?? '');
    final max = double.tryParse(maxStr ?? '');

    if (min == null && max == null) return null;

    if (min != null) {
      if (!allowNegative && min < minAllowed!) {
        return 'Value too low (minimum: $minAllowed)';
      }
    }

    if (max != null && maxAllowed != null && max > maxAllowed) {
      return 'Value too high (maximum: $maxAllowed)';
    }

    if (min != null && max != null && min >= max) {
      return 'Min must be less than Max';
    }

    return null;
  }

  Widget _buildRangeField({
    required String label,
    required TextEditingController minCtrl,
    required TextEditingController maxCtrl,
    double? minAllowed,
    double? maxAllowed,
    bool allowNegative = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: minCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Minimum',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _validateRange(
                  v,
                  maxCtrl.text,
                  minAllowed: minAllowed,
                  maxAllowed: maxAllowed,
                  allowNegative: allowNegative,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: maxCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Maximum',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _validateRange(
                  minCtrl.text,
                  v,
                  minAllowed: minAllowed,
                  maxAllowed: maxAllowed,
                  allowNegative: allowNegative,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxSlider = _selectedUnit == 'Seconds' ? 59.0 : 60.0;
    final minSlider = _selectedUnit == 'Seconds' ? 10.0 : 1.0;

    final double displayValue = _cooldownValue.clamp(minSlider, maxSlider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Threshold Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),

              Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildRangeField(
                      label: 'Air Temperature (°C)',
                      minCtrl: _minTempCtrl,
                      maxCtrl: _maxTempCtrl,
                      minAllowed: -10.0,
                      maxAllowed: 50.0,
                    ),
                    const SizedBox(height: 20),
                    _buildRangeField(
                      label: 'Water Temperature (°C)',
                      minCtrl: _minWaterTempCtrl,
                      maxCtrl: _maxWaterTempCtrl,
                      minAllowed: 10.0,
                      maxAllowed: 40.0,
                    ),
                    const SizedBox(height: 20),
                    _buildRangeField(
                      label: 'Humidity (%)',
                      minCtrl: _minHumCtrl,
                      maxCtrl: _maxHumCtrl,
                      minAllowed: 0.0,
                      maxAllowed: 100.0,
                    ),
                    const SizedBox(height: 20),
                    _buildRangeField(
                      label: 'pH',
                      minCtrl: _minPhCtrl,
                      maxCtrl: _maxPhCtrl,
                      minAllowed: 0.0,
                      maxAllowed: 14.0,
                    ),
                    const SizedBox(height: 20),
                    _buildRangeField(
                      label: 'TDS (ppm)',
                      minCtrl: _minTdsCtrl,
                      maxCtrl: _maxTdsCtrl,
                      minAllowed: 0.0,
                      maxAllowed: 2000.0,
                    ),
                    const SizedBox(height: 20),
                    _buildRangeField(
                      label: 'Turbidity (NTU)',
                      minCtrl: _minTurbCtrl,
                      maxCtrl: _maxTurbCtrl,
                      minAllowed: -1.0,
                      maxAllowed: 100.0,
                      allowNegative: true,
                    ),
                    const SizedBox(height: 30),

                    const Text(
                      'Alert Cooldown',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.blueGrey,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        const Icon(Icons.access_time, color: Colors.blue),
                        const SizedBox(width: 12),
                        const Text('Unit: ', style: TextStyle(fontSize: 16)),
                        DropdownButton<String>(
                          value: _selectedUnit,
                          items: ['Minutes', 'Seconds']
                              .map(
                                (unit) => DropdownMenuItem(
                                  value: unit,
                                  child: Text(unit),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedUnit = value!;
                              _cooldownValue = _selectedUnit == 'Minutes'
                                  ? 5.0
                                  : 30.0;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Slider(
                      value: displayValue,
                      min: minSlider,
                      max: maxSlider,
                      divisions: _selectedUnit == 'Seconds' ? 49 : 59,
                      label: displayValue.round().toString(),
                      activeColor: Colors.blue.shade600,
                      onChanged: (value) {
                        setState(() {
                          _cooldownValue = value;
                        });
                      },
                    ),

                    Center(
                      child: Text(
                        '${displayValue.round()} ${_selectedUnit == 'Seconds' ? 'seconds' : 'minutes'} between same alerts',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.blueGrey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _saveConfig,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
