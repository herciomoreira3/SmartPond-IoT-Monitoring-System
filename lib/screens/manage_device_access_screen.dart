// screens/manage_device_access_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firebase_services.dart';
import '/services/auth_service.dart'; // Pastikan sudah import jika diperlukan

class ManageDeviceAccessScreen extends StatefulWidget {
  const ManageDeviceAccessScreen({super.key});

  @override
  State<ManageDeviceAccessScreen> createState() =>
      _ManageDeviceAccessScreenState();
}

class _ManageDeviceAccessScreenState extends State<ManageDeviceAccessScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Bottom sheet untuk Add User (style sama seperti Threshold Settings di Alerts)
  Future<void> _showAddUserBottomSheet(
    String deviceId,
    String deviceName,
  ) async {
    // Ambil data device dulu untuk tahu allowedUsers saat ini
    final deviceSnap = await FirebaseServices.devicesCollection
        .doc(deviceId)
        .get();
    if (!deviceSnap.exists || !mounted) return;

    final deviceData = deviceSnap.data() as Map<String, dynamic>?;
    if (deviceData == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid device data')));
      return;
    }

    final List<String> currentAllowedUsers = List<String>.from(
      deviceData['allowedUsers'] ?? [],
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Penting agar bisa scroll & full height
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: StatefulBuilder(
              builder: (context, setBottomSheetState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drag handle (opsional, tapi bagus untuk UX modern)
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),

                    // Title dengan icon
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_add,
                            color: Colors.blue,
                            size: 28,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              'Add User to $deviceName',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Search field
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by email or name...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                        ),
                        onChanged: (value) {
                          setBottomSheetState(() {
                            _searchQuery = value.toLowerCase();
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 20),

                    // List user
                    Flexible(
                      child: StreamBuilder<QuerySnapshot>(
                        stream: FirebaseServices.usersCollection
                            .where('role', isEqualTo: 'user')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          if (!snapshot.hasData) {
                            return const Center(
                              child: Text('Error loading users'),
                            );
                          }

                          final users = snapshot.data!.docs.where((doc) {
                            final userData =
                                doc.data() as Map<String, dynamic>?;
                            if (userData == null) return false;

                            final uid = doc.id;
                            final email =
                                (userData['email'] as String?)?.toLowerCase() ??
                                '';
                            final name =
                                (userData['name'] as String?)?.toLowerCase() ??
                                '';

                            final isAlreadyAssigned = currentAllowedUsers
                                .contains(uid);
                            final matchSearch =
                                _searchQuery.isEmpty ||
                                email.contains(_searchQuery) ||
                                name.contains(_searchQuery);

                            return !isAlreadyAssigned && matchSearch;
                          }).toList();

                          if (users.isEmpty) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24.0),
                                child: Text(
                                  'No available users\n(all already assigned or not found)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            );
                          }

                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: users.length,
                            itemBuilder: (context, index) {
                              final userDoc = users[index];
                              final uid = userDoc.id;
                              final userData =
                                  userDoc.data() as Map<String, dynamic>?;
                              if (userData == null)
                                return const SizedBox.shrink();

                              final email =
                                  userData['email'] as String? ?? 'No email';
                              final name =
                                  userData['name'] as String? ?? 'No name';

                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: Colors.blue.shade100,
                                    child: Text(
                                      name.isNotEmpty
                                          ? name[0].toUpperCase()
                                          : 'U',
                                      style: const TextStyle(
                                        color: Color.fromARGB(
                                          255,
                                          21,
                                          101,
                                          192,
                                        ),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    email,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.add_circle_outline,
                                    color: Colors.green,
                                  ),
                                  onTap: () async {
                                    await FirebaseServices.assignUserToDevice(
                                      deviceId: deviceId,
                                      userUid: uid,
                                    );
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '$email added to $deviceName',
                                          ),
                                          backgroundColor:
                                              Colors.green.shade700,
                                        ),
                                      );
                                      setState(() {}); // Refresh main screen
                                    }
                                    Navigator.pop(context);
                                  },
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),

                    // Tombol action di bawah
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                          // Tidak perlu tombol "Add" karena add dilakukan via tap list item
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );

    // Reset setelah bottom sheet ditutup
    _searchController.clear();
    if (mounted) setState(() => _searchQuery = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseServices.getAccessibleDevicesStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.devices_other, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No registered devices yet',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          final devices = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: devices.length,
            itemBuilder: (context, index) {
              final deviceDoc = devices[index];
              final deviceId = deviceDoc.id;
              final data = deviceDoc.data() as Map<String, dynamic>? ?? {};
              final deviceName = data['name'] as String? ?? 'Device $deviceId';
              final allowedUsers = List<String>.from(
                data['allowedUsers'] ?? [],
              );

              return Card(
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                margin: const EdgeInsets.only(bottom: 16),
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade600,
                    child: const Icon(Icons.device_hub, color: Colors.white),
                  ),
                  title: Text(
                    deviceName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  subtitle: Text(
                    '${allowedUsers.length} users have access',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  children: [
                    if (allowedUsers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No users assigned yet',
                          style: TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      ...allowedUsers.map(
                        (uid) => FutureBuilder<DocumentSnapshot>(
                          future: FirebaseServices.usersCollection
                              .doc(uid)
                              .get(),
                          builder: (context, userSnap) {
                            if (!userSnap.hasData) {
                              return const ListTile(title: Text('Loading...'));
                            }

                            final userData =
                                userSnap.data!.data()
                                    as Map<String, dynamic>? ??
                                {};
                            final email =
                                userData['email'] as String? ?? 'No email';
                            final name =
                                userData['name'] as String? ?? 'No name';

                            return Card(
                              margin: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 3,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: Colors.green.shade100,
                                  child: Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : 'U',
                                    style: const TextStyle(
                                      color: Color.fromARGB(255, 46, 125, 50),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  email,
                                  style: const TextStyle(
                                    color: Color.fromARGB(255, 117, 117, 117),
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.remove_circle,
                                    color: Color.fromARGB(255, 244, 67, 54),
                                  ),
                                  onPressed: () async {
                                    await FirebaseServices.removeUserFromDevice(
                                      deviceId: deviceId,
                                      userUid: uid,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '$email removed from $deviceName',
                                        ),
                                        backgroundColor: Colors.orange.shade700,
                                      ),
                                    );
                                    setState(() {});
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.person_add),
                        label: const Text('Add User'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade600,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () =>
                            _showAddUserBottomSheet(deviceId, deviceName),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
