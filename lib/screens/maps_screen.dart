import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_popup/flutter_map_marker_popup.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../services/firebase_services.dart';

class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  final MapController _mapController = MapController();
  late final PopupController _popupController = PopupController();

  LatLng? _selectedLocation;
  bool _isEditMode = false;
  String? _editingDeviceId;
  String? _editingDeviceName;
  LatLng? _existingLocation;

  List<Map<String, dynamic>> _accessibleDevices = [];
  bool _devicesLoaded = false;
  bool _devicesLoading = false;

  bool _isSaving = false;
  bool _isCompressing = false;
  bool _isUploading = false;

  bool _showActiveOnly = true;

  final DateFormat _dateFormat = DateFormat('dd MMM yyyy, HH:mm');

  final Map<String, bool> _activeStatus = {};
  Timer? _refreshTimer;

  // Role checking (sama seperti di AlertsScreen)
  bool _isAdmin = false;
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _checkUserRole(); // Cek role admin
    _loadAccessibleDevices();
    _startStatusRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  /// Cek apakah user adalah admin (sama seperti di AlertsScreen)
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
      debugPrint('Error checking role: $e');
      setState(() {
        _isLoadingRole = false;
        _isAdmin = false;
      });
    }
  }

  Future<void> _loadAccessibleDevices() async {
    if (_devicesLoaded || _devicesLoading) return;
    setState(() => _devicesLoading = true);

    try {
      final snapshot =
          await FirebaseServices.getAccessibleDevicesStream().first;

      final List<Map<String, dynamic>> devices = [];
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final id = doc.id;
        final name = data['name'] as String? ?? 'Device $id';
        devices.add({'deviceId': id, 'deviceName': name});
      }

      setState(() {
        _accessibleDevices = devices;
        _devicesLoaded = true;
        _devicesLoading = false;
      });

      // Load status awal
      _updateActiveStatus();
    } catch (e) {
      debugPrint('Error loading accessible devices: $e');
      setState(() => _devicesLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load device list')),
        );
      }
    }
  }

  void _startStatusRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 16), (timer) {
      if (mounted) {
        _updateActiveStatus(); // Hanya update status, bukan rebuild map
      }
    });
  }

  Future<void> _updateActiveStatus() async {
    try {
      final snapshot = await FirebaseServices.devicesCollection.get();

      final Map<String, bool> newStatus = {};
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final deviceId = doc.id;
        final updatedAt = data['updatedAt'] as Timestamp?;
        newStatus[deviceId] = _isActive(updatedAt);
      }

      // Update hanya jika ada perubahan (hindari setState tidak perlu)
      if (!_mapsAreEqual(_activeStatus, newStatus)) {
        setState(() {
          _activeStatus.clear();
          _activeStatus.addAll(newStatus);
        });
      }
    } catch (e) {
      debugPrint('Error updating active status: $e');
    }
  }

  bool _mapsAreEqual(Map<String, bool> a, Map<String, bool> b) {
    if (a.length != b.length) return false;
    for (var entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  bool _isActive(Timestamp? timestamp) {
    if (timestamp == null) return false;
    final diff = DateTime.now().difference(timestamp.toDate()).inMinutes;
    return diff <= 0.3; // 18 detik
  }

  String _formatLastSeen(Timestamp? timestamp) {
    if (timestamp == null) return 'Never';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return _dateFormat.format(date);
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.blueGrey[700]),
          const SizedBox(width: 12),
          Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              color: valueColor ?? Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDevicePopup(Map<String, dynamic> locationData) {
    final String deviceId = locationData['deviceId'] ?? 'Unknown';

    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseServices.devicesCollection.doc(deviceId).get(),
      builder: (context, deviceSnapshot) {
        if (deviceSnapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (deviceSnapshot.hasError ||
            !deviceSnapshot.hasData ||
            !deviceSnapshot.data!.exists) {
          return const SizedBox(
            height: 200,
            child: Center(child: Text('Error loading device info')),
          );
        }

        final deviceData = deviceSnapshot.data!.data() as Map<String, dynamic>;
        final updatedAt = deviceData['updatedAt'] as Timestamp?;
        final bool isActive = _isActive(updatedAt);
        final String lastSeen = _formatLastSeen(updatedAt);

        return Card(
          elevation: 10,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isActive
                    ? [Colors.green.shade50, Colors.green.shade100]
                    : [Colors.white, Colors.grey.shade50],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 8,
                      backgroundColor: isActive ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        locationData['deviceName'] ?? 'Pond',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isActive
                              ? Colors.green.shade900
                              : Colors.black87,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => _popupController.hideAllPopups(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const Divider(height: 24),
                _buildInfoRow(Icons.tag, 'Device ID', deviceId),
                _buildInfoRow(
                  isActive ? Icons.wifi : Icons.wifi_off,
                  'Status',
                  isActive ? 'Active' : 'Inactive',
                  valueColor: isActive ? Colors.green[700] : Colors.red[700],
                ),
                _buildInfoRow(Icons.access_time_filled, 'Last Seen', lastSeen),
                _buildInfoRow(
                  Icons.place,
                  'Latitude',
                  locationData['latitude'].toStringAsFixed(6),
                ),
                _buildInfoRow(
                  Icons.place,
                  'Longitude',
                  locationData['longitude'].toStringAsFixed(6),
                ),
                if (locationData['photoUrl'] != null) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      locationData['photoUrl'],
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const Center(child: CircularProgressIndicator()),
                      errorBuilder: (_, __, ___) => Container(
                        height: 180,
                        color: Colors.grey[300],
                        child: const Center(
                          child: Text('Failed to load photo'),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeviceSelectionBottomSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Select Device to Edit Location',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            if (_devicesLoading)
              const Center(child: CircularProgressIndicator())
            else if (_accessibleDevices.isEmpty)
              const Text(
                'No accessible devices',
                style: TextStyle(color: Colors.red),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _accessibleDevices.length,
                  itemBuilder: (context, index) {
                    final device = _accessibleDevices[index];
                    final deviceId = device['deviceId'] as String;
                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseServices.deviceLocationDoc(
                        deviceId,
                      ).get(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const ListTile(title: Text('Loading...'));
                        }
                        if (snapshot.hasError) {
                          return ListTile(
                            title: const Text('Error'),
                            subtitle: Text(snapshot.error.toString()),
                          );
                        }
                        final hasLocation = snapshot.data?.exists ?? false;
                        return ListTile(
                          title: Text(device['deviceName'] as String),
                          subtitle: Text('ID: $deviceId'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.edit_location),
                              if (hasLocation)
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () async {
                                    await FirebaseServices.deleteDeviceLocation(
                                      deviceId,
                                    );
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Location deleted successfully',
                                          ),
                                        ),
                                      );
                                    }
                                    Navigator.pop(context);
                                    _showDeviceSelectionBottomSheet();
                                  },
                                ),
                            ],
                          ),
                          onTap: () async {
                            Navigator.pop(context);
                            final loc = await _getDeviceLocation(deviceId);
                            setState(() {
                              _isEditMode = true;
                              _editingDeviceId = deviceId;
                              _editingDeviceName =
                                  device['deviceName'] as String;
                              _selectedLocation = null;
                              _existingLocation = loc;
                            });
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Editing location for ${device['deviceName']}',
                                  ),
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            }
                          },
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<LatLng?> _getDeviceLocation(String deviceId) async {
    try {
      final doc = await FirebaseServices.deviceLocationDoc(deviceId).get();
      if (!doc.exists) return null;
      final data = doc.data() as Map<String, dynamic>?;
      if (data == null) return null;
      final lat = (data['latitude'] as num?)?.toDouble();
      final lng = (data['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      return LatLng(lat, lng);
    } catch (e) {
      debugPrint('Error getting device location: $e');
      return null;
    }
  }

  Future<void> _saveLocation({
    required double latitude,
    required double longitude,
    required File? photoFile,
  }) async {
    setState(() => _isSaving = true);
    try {
      String? photoUrl;
      if (photoFile != null) {
        photoUrl = await FirebaseServices.uploadDevicePhoto(
          deviceId: _editingDeviceId!,
          photoFile: photoFile,
        );
        try {
          await photoFile.delete();
        } catch (_) {}
      }
      await FirebaseServices.setDeviceLocation(
        deviceId: _editingDeviceId!,
        deviceName: _editingDeviceName!,
        latitude: latitude,
        longitude: longitude,
        photoUrl: photoUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save location: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        _resetEditState();
      }
    }
  }

  void _showEditBottomSheet() {
    if (_editingDeviceId == null) return;

    final latCtrl = TextEditingController(
      text:
          _selectedLocation?.latitude.toStringAsFixed(8) ??
          _existingLocation?.latitude.toStringAsFixed(8) ??
          '',
    );
    final lngCtrl = TextEditingController(
      text:
          _selectedLocation?.longitude.toStringAsFixed(8) ??
          _existingLocation?.longitude.toStringAsFixed(8) ??
          '',
    );
    File? photoFile;
    Uint8List? previewBytes;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Edit Location: $_editingDeviceName',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          border: OutlineInputBorder(),
                          hintText: 'Example: -6.200000',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          border: OutlineInputBorder(),
                          hintText: 'Example: 106.800000',
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Select Pond Photo (Optional)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          ElevatedButton.icon(
                            icon: const Icon(Icons.photo_library),
                            label: const Text('Gallery'),
                            onPressed: () async {
                              final picker = ImagePicker();
                              final picked = await picker.pickImage(
                                source: ImageSource.gallery,
                              );
                              if (picked == null) return;
                              setSheetState(() => _isCompressing = true);
                              try {
                                final original = File(picked.path);
                                final compressed = await _compressImage(
                                  original,
                                );
                                if (compressed != null) {
                                  photoFile = compressed;
                                  previewBytes = await compressed.readAsBytes();
                                  setSheetState(() {});
                                }
                              } finally {
                                setSheetState(() => _isCompressing = false);
                              }
                            },
                          ),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.camera_alt),
                            label: const Text('Camera'),
                            onPressed: () async {
                              final picker = ImagePicker();
                              final picked = await picker.pickImage(
                                source: ImageSource.camera,
                              );
                              if (picked == null) return;
                              setSheetState(() => _isCompressing = true);
                              try {
                                final original = File(picked.path);
                                final compressed = await _compressImage(
                                  original,
                                );
                                if (compressed != null) {
                                  photoFile = compressed;
                                  previewBytes = await compressed.readAsBytes();
                                  setSheetState(() {});
                                }
                              } finally {
                                setSheetState(() => _isCompressing = false);
                              }
                            },
                          ),
                        ],
                      ),
                      if (previewBytes != null) ...[
                        const SizedBox(height: 20),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            previewBytes!,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                      const SizedBox(height: 30),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _resetEditState();
                            },
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: () async {
                              final lat = double.tryParse(latCtrl.text.trim());
                              final lng = double.tryParse(lngCtrl.text.trim());
                              if (lat == null || lng == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please enter valid coordinates',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.pop(sheetContext);
                              setState(() => _isUploading = true);
                              try {
                                await _saveLocation(
                                  latitude: lat,
                                  longitude: lng,
                                  photoFile: photoFile,
                                );
                              } finally {
                                if (mounted)
                                  setState(() => _isUploading = false);
                              }
                            },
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
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isCompressing)
              const ModalBarrier(dismissible: false, color: Colors.black45),
            if (_isCompressing)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      strokeWidth: 5,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Compressing image...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _resetEditState() {
    setState(() {
      _isEditMode = false;
      _editingDeviceId = null;
      _editingDeviceName = null;
      _selectedLocation = null;
      _existingLocation = null;
      _isSaving = false;
    });
  }

  void _recenterAllPins(List<Marker> markers) {
    if (markers.isEmpty) {
      _mapController.move(const LatLng(-2.5, 118.0), 5.0);
      return;
    }

    final points = markers.map((m) => m.point).toList();

    if (points.length == 1) {
      _mapController.move(points.first, 15.0);
      return;
    }

    final bounds = LatLngBounds.fromPoints(points);

    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(80)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: Colors.grey.shade50,
          body: Stack(
            children: [
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseServices.getDeviceLocationsStream(),
                builder: (context, locationSnapshot) {
                  if (locationSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (locationSnapshot.hasError) {
                    return const Center(
                      child: Text('Unable to connect to server'),
                    );
                  }

                  final locationDocs = locationSnapshot.data?.docs ?? [];

                  final List<Marker> markers = [];
                  for (var doc in locationDocs) {
                    final data = doc.data() as Map<String, dynamic>;
                    final deviceId = data['deviceId'] as String?;
                    if (deviceId == null) continue;

                    if (!_accessibleDevices.any(
                      (d) => d['deviceId'] == deviceId,
                    ))
                      continue;

                    final lat = (data['latitude'] as num?)?.toDouble();
                    final lng = (data['longitude'] as num?)?.toDouble();
                    if (lat == null || lng == null) continue;

                    final isActive = _activeStatus[deviceId] ?? false;
                    if ((_showActiveOnly && !isActive) ||
                        (!_showActiveOnly && isActive))
                      continue;

                    markers.add(
                      Marker(
                        point: LatLng(lat, lng),
                        width: 80,
                        height: 80,
                        child: Icon(
                          Icons.location_on,
                          color: isActive ? Colors.green : Colors.red,
                          size: 48,
                          shadows: const [
                            Shadow(
                              blurRadius: 10,
                              color: Colors.black54,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (_isEditMode && _existingLocation != null) {
                    markers.add(
                      Marker(
                        point: _existingLocation!,
                        width: 80,
                        height: 80,
                        child: const Icon(
                          Icons.lock,
                          color: Colors.blue,
                          size: 48,
                          shadows: [
                            Shadow(
                              blurRadius: 10,
                              color: Colors.black54,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (_isEditMode && _selectedLocation != null) {
                    markers.add(
                      Marker(
                        point: _selectedLocation!,
                        width: 80,
                        height: 80,
                        child: const Icon(
                          Icons.center_focus_strong,
                          color: Colors.green,
                          size: 48,
                          shadows: [
                            Shadow(
                              blurRadius: 10,
                              color: Colors.black54,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: const LatLng(-2.5, 118.0),
                          initialZoom: 5.0,
                          onTap: _isEditMode
                              ? (_, LatLng point) {
                                  setState(() => _selectedLocation = point);
                                  _showEditBottomSheet();
                                }
                              : null,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                            subdomains: const ['a', 'b', 'c'],
                            userAgentPackageName: 'com.example.smartpond',
                          ),
                          PopupMarkerLayer(
                            options: PopupMarkerLayerOptions(
                              markers: markers,
                              popupController: _popupController,
                              popupDisplayOptions: PopupDisplayOptions(
                                builder: (context, marker) {
                                  Map<String, dynamic>? deviceData;
                                  for (var doc in locationDocs) {
                                    final d =
                                        doc.data() as Map<String, dynamic>;
                                    final lat = (d['latitude'] as num?)
                                        ?.toDouble();
                                    final lng = (d['longitude'] as num?)
                                        ?.toDouble();
                                    if (lat != null &&
                                        lng != null &&
                                        (lat - marker.point.latitude).abs() <
                                            0.00001 &&
                                        (lng - marker.point.longitude).abs() <
                                            0.00001) {
                                      deviceData = d;
                                      break;
                                    }
                                  }
                                  return deviceData != null
                                      ? _buildDevicePopup(deviceData)
                                      : const SizedBox.shrink();
                                },
                              ),
                              markerTapBehavior:
                                  MarkerTapBehavior.togglePopupAndHideRest(),
                              markerCenterAnimation: null,
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        bottom: 80,
                        right: 16,
                        child: FloatingActionButton(
                          heroTag: "recenter",
                          onPressed: () => _recenterAllPins(markers),
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade600,
                          child: const Icon(Icons.my_location),
                        ),
                      ),
                    ],
                  );
                },
              ),
              Positioned(
                bottom: 20,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Active Only',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch.adaptive(
                        value: _showActiveOnly,
                        activeColor: Colors.green.shade600,
                        onChanged: (value) =>
                            setState(() => _showActiveOnly = value),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: _isAdmin
              ? FloatingActionButton(
                  heroTag: "edit",
                  onPressed: _isEditMode
                      ? _resetEditState
                      : _showDeviceSelectionBottomSheet,
                  backgroundColor: _isEditMode
                      ? Colors.red.shade600
                      : Colors.blue.shade600,
                  child: Icon(
                    _isEditMode ? Icons.close : Icons.edit_location_alt,
                    color: Colors.white,
                  ),
                )
              : null,
        ),

        // Loading overlay untuk proses save/upload
        if (_isUploading)
          const ModalBarrier(dismissible: false, color: Colors.black45),
        if (_isUploading)
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  strokeWidth: 5,
                ),
                SizedBox(height: 16),
                Text(
                  'Saving location...',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<File?> _compressImage(File originalFile) async {
    try {
      final dir = originalFile.parent.path;
      final targetPath =
          '$dir/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final result = await FlutterImageCompress.compressAndGetFile(
        originalFile.absolute.path,
        targetPath,
        quality: 80,
        minWidth: 800,
        minHeight: 800,
      );
      return result != null ? File(result.path) : null;
    } catch (e) {
      debugPrint('Image compress error: $e');
      return null;
    }
  }
}
