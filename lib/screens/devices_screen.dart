// screens/devices_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../services/firebase_services.dart';
import '../services/mqtt_services.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  String? _activeConfigId;
  String? _activeConfigName;
  String? _activeTopic;
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _loadActiveConfigAndConnect();
  }

  Future<void> _loadActiveConfigAndConnect() async {
    final config = await FirebaseServices.getActiveMqttConfig();
    if (!mounted) return;

    setState(() {
      _activeConfigId = config?['id'] as String?;
      _activeConfigName = config?['name'] as String?;
      _activeTopic = config?['activeTopic'] as String?;
    });

    if (_activeConfigId != null &&
        _activeTopic != null &&
        _activeTopic!.isNotEmpty) {
      await MqttServices.connect();
    }
  }

  Future<void> _onRefresh() async {
    await _loadActiveConfigAndConnect();
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openAddConfig() async {
    final success = await showModalBottomSheet<bool?>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const AddMqttConfigBottomSheet(),
    );

    if (success == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New config saved successfully!')),
      );
      _loadActiveConfigAndConnect();
    }
  }

  Future<void> _openEditConfig(
    Map<String, dynamic> data,
    String configId,
  ) async {
    final success = await showModalBottomSheet<bool?>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          EditMqttConfigBottomSheet(editData: data, configId: configId),
    );

    if (success == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Config updated successfully!')),
      );
      _loadActiveConfigAndConnect();
    }
  }

  Future<void> _activateConfig(
    String configId,
    String configName,
    String? topic,
  ) async {
    if (_isConnecting) return;

    setState(() => _isConnecting = true);

    await MqttServices.disconnect();
    await FirebaseServices.setActiveMqttConfig(
      configId: configId,
      configName: configName,
      activeTopic: topic ?? '',
    );

    if (mounted) {
      setState(() {
        _activeConfigId = configId;
        _activeConfigName = configName;
        _activeTopic = topic;
      });
    }

    final success = await MqttServices.connect();

    if (mounted) {
      if (!success) {
        setState(() {
          _activeConfigId = null;
          _activeConfigName = null;
          _activeTopic = null;
        });
        await FirebaseServices.clearActiveMqttConfig();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success ? '✅ Connected to $configName' : '❌ Failed to connect',
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );

      setState(() => _isConnecting = false);
    }
  }

  Future<void> _disconnectConfig() async {
    setState(() => _isConnecting = true);

    await MqttServices.disconnect();
    await FirebaseServices.clearActiveMqttConfig();

    if (mounted) {
      setState(() {
        _activeConfigId = null;
        _activeConfigName = null;
        _activeTopic = null;
        _isConnecting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disconnected successfully')),
      );
    }
  }

  void _showDeleteDialog(String configId, String configName) {
    showDialog(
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
                  'Delete "$configName"?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ],
        ),
        content: const Text('This config will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () async {
              await FirebaseServices.deleteMqttConfig(configId);
              Navigator.pop(ctx);
              if (configId == _activeConfigId && mounted) {
                await _disconnectConfig();
              }
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Config deleted')));
                _loadActiveConfigAndConnect();
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  bool _isDeviceActive(Timestamp? timestamp) {
    if (timestamp == null) return false;
    final diff = DateTime.now().difference(timestamp.toDate()).inMinutes;
    return diff <= 0.1;
  }

  Stream<DateTime> get _periodicStream {
    return Stream.periodic(const Duration(seconds: 16), (_) => DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        color: Colors.blue.shade600,
        backgroundColor: Colors.white,
        displacement: 40,
        strokeWidth: 3,
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseServices.getConfigStatusStream(),
            builder: (context, snapshot) {
              // === PERBAIKAN: Gunakan IIFE untuk hindari error ternary ===
              final bool isConnected = () {
                if (snapshot.hasData && snapshot.data!.exists) {
                  final data = snapshot.data!.data() as Map<String, dynamic>?;
                  return data?['hasConnection'] as bool? ?? false;
                }
                return false;
              }();

              return _buildConfigList(isConnected);
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add_mqtt_config',
        onPressed: _openAddConfig,
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        tooltip: 'Add MQTT Config',
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }

  Widget _buildConfigList(bool isConnected) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseServices.getMqttConfigsStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.network_wifi_rounded, size: 80, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'No MQTT config yet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 8),
                Text(
                  'Tap + to add config',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return StreamBuilder<DateTime>(
          stream: _periodicStream,
          builder: (context, _) {
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data() as Map<String, dynamic>;
                final configId = doc.id;
                final name = data['name'] ?? 'Unnamed';
                final broker = data['broker'] ?? '-';
                final port = data['port']?.toString() ?? '1883';
                final username = data['username'] as String?;
                final topicList = (data['topics'] as List<dynamic>?) ?? [];

                final bool isActive =
                    configId == _activeConfigId && isConnected;

                Widget cardContent = Card(
                  clipBehavior: Clip.hardEdge,
                  elevation: 8,
                  shadowColor: Colors.black.withOpacity(0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isActive
                            ? [Colors.green.shade50, Colors.green.shade100]
                            : [Colors.white, Colors.grey.shade50],
                      ),
                    ),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.green.shade300
                                    : Colors.grey.shade300,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isActive
                                    ? Icons.check_circle
                                    : Icons.settings_ethernet,
                                color: isActive
                                    ? Colors.green.shade900
                                    : Colors.grey.shade700,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: isActive
                                      ? Colors.green.shade900
                                      : Colors.black87,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildInfoRow(Icons.dns, '$broker:$port'),
                        const SizedBox(height: 10),
                        _buildInfoRow(
                          Icons.person,
                          username ?? 'No username',
                          color: username == null ? Colors.grey.shade600 : null,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Topics:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (topicList.isEmpty)
                          Text(
                            'No topics defined',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          )
                        else
                          SizedBox(
                            height: 80,
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: topicList
                                    .map(
                                      (topic) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '• ',
                                              style: TextStyle(
                                                color: Colors.blue.shade700,
                                                fontSize: 15,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                topic.toString(),
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  color: Colors.blue.shade800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        if (isActive) ...[
                          const Text(
                            'Registered Devices',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildRegisteredDevicesList(),
                          const SizedBox(height: 20),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: _isConnecting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 3,
                                    ),
                                  )
                                : Icon(
                                    isActive
                                        ? Icons.power_settings_new
                                        : Icons.login,
                                    size: 22,
                                  ),
                            label: Text(
                              _isConnecting
                                  ? 'Connecting...'
                                  : (isActive ? 'Disconnect' : 'Connect'),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isActive
                                  ? Colors.red.shade600
                                  : Colors.blue.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                              elevation: 5,
                            ),
                            onPressed: _isConnecting
                                ? null
                                : () => isActive
                                      ? _disconnectConfig()
                                      : _activateConfig(
                                          configId,
                                          name,
                                          topicList.isNotEmpty
                                              ? topicList[0] as String
                                              : null,
                                        ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            isActive ? 'Connected ✅' : 'Disconnected',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: isActive
                                  ? Colors.green.shade800
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                if (!isActive) {
                  return Dismissible(
                    key: Key(configId),
                    background: Container(
                      decoration: BoxDecoration(
                        color: Colors.green.shade600,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.only(left: 30),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.edit, color: Colors.white, size: 28),
                          SizedBox(height: 6),
                          Text(
                            'Edit',
                            style: TextStyle(color: Colors.white, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    secondaryBackground: Container(
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 30),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.delete, color: Colors.white, size: 28),
                          SizedBox(height: 6),
                          Text(
                            'Delete',
                            style: TextStyle(color: Colors.white, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    confirmDismiss: (direction) async {
                      if (direction == DismissDirection.startToEnd) {
                        _openEditConfig(data, configId);
                        return false;
                      } else if (direction == DismissDirection.endToStart) {
                        _showDeleteDialog(configId, name);
                        return false;
                      }
                      return false;
                    },
                    child: cardContent,
                  );
                }

                return cardContent;
              },
            );
          },
        );
      },
    );
  }

  Widget _buildRegisteredDevicesList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseServices.devicesCollection.snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Text(
            'No devices registered',
            style: TextStyle(color: Colors.grey, fontSize: 14),
          );
        }

        final deviceWidgets = snapshot.data!.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final deviceName = data['name'] ?? 'Device ${doc.id}';
          final updatedAt = data['updatedAt'] as Timestamp?;

          final isActive = _isDeviceActive(updatedAt);

          return Container(
            constraints: const BoxConstraints(minWidth: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive ? Colors.green.shade300 : Colors.red.shade300,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: isActive
                      ? Colors.green.shade100.withOpacity(0.4)
                      : Colors.red.shade100.withOpacity(0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 6,
                  backgroundColor: isActive ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    deviceName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? Colors.green.shade900
                          : Colors.red.shade900,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          );
        }).toList();

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.start,
          children: deviceWidgets,
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String text, {Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade700),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14.5,
              color: color ?? Colors.grey.shade800,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// AddMqttConfigBottomSheet dan EditMqttConfigBottomSheet tetap sama seperti kode kamu
// (tidak ada error di bagian ini, jadi tidak perlu diubah)

class AddMqttConfigBottomSheet extends StatefulWidget {
  const AddMqttConfigBottomSheet({super.key});

  @override
  State<AddMqttConfigBottomSheet> createState() =>
      _AddMqttConfigBottomSheetState();
}

class _AddMqttConfigBottomSheetState extends State<AddMqttConfigBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brokerController = TextEditingController();
  final _portController = TextEditingController(text: '1883');
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _topicController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _brokerController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _saveConfig() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final topic = _topicController.text.trim().isNotEmpty
        ? _topicController.text.trim()
        : null;

    final data = {
      'name': _nameController.text.trim(),
      'broker': _brokerController.text.trim(),
      'port': int.tryParse(_portController.text) ?? 1883,
      'username': _usernameController.text.trim().isNotEmpty
          ? _usernameController.text.trim()
          : null,
      'password': _passwordController.text,
      'topics': topic != null ? [topic] : [],
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      await FirebaseServices.addMqttConfig(data);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add MQTT Config',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Config Name *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.label),
                      ),
                      validator: (v) =>
                          v?.trim().isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _brokerController,
                      decoration: const InputDecoration(
                        labelText: 'Broker URL *',
                        hintText: 'e.g., broker.emqx.io',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.public),
                      ),
                      validator: (v) =>
                          v?.trim().isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _portController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Port',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.numbers),
                      ),
                      validator: (v) {
                        final p = int.tryParse(v ?? '');
                        if (p == null || p < 1 || p > 65535)
                          return 'Invalid port';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(
                        labelText: 'Username (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _topicController,
                      decoration: const InputDecoration(
                        labelText: 'Topic (e.g., sensor/data)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.rss_feed),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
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
            ],
          ),
        ),
      ),
    );
  }
}

class EditMqttConfigBottomSheet extends StatefulWidget {
  final Map<String, dynamic> editData;
  final String configId;

  const EditMqttConfigBottomSheet({
    super.key,
    required this.editData,
    required this.configId,
  });

  @override
  State<EditMqttConfigBottomSheet> createState() =>
      _EditMqttConfigBottomSheetState();
}

class _EditMqttConfigBottomSheetState extends State<EditMqttConfigBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _brokerController;
  late final TextEditingController _portController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _topicController;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.editData['name'] ?? '',
    );
    _brokerController = TextEditingController(
      text: widget.editData['broker'] ?? '',
    );
    _portController = TextEditingController(
      text: widget.editData['port']?.toString() ?? '1883',
    );
    _usernameController = TextEditingController(
      text: widget.editData['username'] ?? '',
    );
    _passwordController = TextEditingController(
      text: widget.editData['password'] ?? '',
    );
    final topics = (widget.editData['topics'] as List<dynamic>?) ?? [];
    _topicController = TextEditingController(
      text: topics.isNotEmpty ? topics[0].toString() : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brokerController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _updateConfig() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final topic = _topicController.text.trim().isNotEmpty
        ? _topicController.text.trim()
        : null;

    final updates = {
      'name': _nameController.text.trim(),
      'broker': _brokerController.text.trim(),
      'port': int.tryParse(_portController.text) ?? 1883,
      if (_usernameController.text.trim().isNotEmpty)
        'username': _usernameController.text.trim(),
      if (_passwordController.text.isNotEmpty)
        'password': _passwordController.text,
      'topics': topic != null ? [topic] : [],
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await FirebaseServices.updateMqttConfig(widget.configId, updates);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Edit MQTT Config',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Config Name *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.label),
                      ),
                      validator: (v) =>
                          v?.trim().isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _brokerController,
                      decoration: const InputDecoration(
                        labelText: 'Broker URL *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.public),
                      ),
                      validator: (v) =>
                          v?.trim().isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _portController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Port',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.numbers),
                      ),
                      validator: (v) {
                        final p = int.tryParse(v ?? '');
                        if (p == null || p < 1 || p > 65535)
                          return 'Invalid port';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(
                        labelText: 'Username (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password (leave blank to keep)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _topicController,
                      decoration: const InputDecoration(
                        labelText: 'Topic (e.g., sensor/data)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.rss_feed),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _updateConfig,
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
                        : const Text('Update'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
