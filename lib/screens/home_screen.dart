// screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../widgets/custom_app_bar.dart';
import '../widgets/custom_bottom_nav_bar.dart';
import 'dashboard_screen.dart';
import 'alerts_screen.dart';
import 'history_screen.dart';
import 'devices_screen.dart';
import 'manage_device_access_screen.dart';
import 'maps_screen.dart';
import 'manual_screen.dart'; // BARU: Import ManualScreen
import '../services/firebase_services.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  // Role checking
  String _role = 'user';
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _checkUserRole();

    // OneSignal click handler
    OneSignal.Notifications.addClickListener((event) {
      final data = event.notification.additionalData;
      if (data != null && data['screen'] == 'alerts') {
        setState(() => _selectedIndex = 1);
      }
    });
  }

  /// Cek role user sekali
  Future<void> _checkUserRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _isLoadingRole = false;
        _role = 'user';
      });
      return;
    }

    try {
      final userDoc = await FirebaseServices.usersCollection.doc(uid).get();
      final role =
          (userDoc.data() as Map<String, dynamic>?)?['role'] as String? ??
          'user';
      setState(() {
        _role = role;
        _isLoadingRole = false;
      });
    } catch (e) {
      debugPrint('Error checking role: $e');
      setState(() {
        _isLoadingRole = false;
        _role = 'user';
      });
    }
  }

  // Callback untuk navigasi dari dashboard
  void _navigateToAlerts() {
    setState(() => _selectedIndex = 1);
  }

  void _navigateToHistory(String deviceId) {
    HistoryScreen.selectedDeviceId = deviceId;
    setState(() => _selectedIndex = 2);
  }

  // Stream untuk total unread alerts sesuai hak akses (sama seperti di AlertsScreen)
  Stream<int> _getUnreadCountStream() {
    return FirebaseServices.getAccessibleAlertsStream(
      unreadOnly: true,
      limit: 200,
    ).map((snapshot) => snapshot.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingRole) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final bool isAdmin = _role == 'admin';

    // Pages dinamis
    final List<Widget> pages = [
      DashboardScreen(
        onNavigateToAlerts: (_) => _navigateToAlerts(),
        onNavigateToHistory: _navigateToHistory,
      ),
      const AlertsScreen(),
      const HistoryScreen(),
      if (isAdmin) const DevicesScreen(),
      if (isAdmin) const ManageDeviceAccessScreen(),
      const MapsScreen(),
      if (!isAdmin) const ManualScreen(),
    ];

    // Titles dinamis
    final List<String> pageTitles = [
      'Dashboard',
      'Alerts',
      'History',
      if (isAdmin) 'Devices',
      if (isAdmin) 'Access',
      'Maps',
      if (!isAdmin) 'Manual',
    ];

    // Destinations dinamis dengan badge unread di icon Alerts
    final List<NavigationDestination> destinations = [
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: '',
      ),
      NavigationDestination(
        icon: Stack(
          children: [
            const Icon(Icons.notifications_outlined),
            StreamBuilder<int>(
              stream: _getUnreadCountStream(),
              builder: (context, snapshot) {
                final unreadCount = snapshot.data ?? 0;
                if (unreadCount == 0) return const SizedBox.shrink();

                return Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        selectedIcon: Stack(
          children: [
            const Icon(Icons.notifications),
            StreamBuilder<int>(
              stream: _getUnreadCountStream(),
              builder: (context, snapshot) {
                final unreadCount = snapshot.data ?? 0;
                if (unreadCount == 0) return const SizedBox.shrink();

                return Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : unreadCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        label: '',
      ),
      const NavigationDestination(
        icon: Icon(Icons.history_outlined),
        selectedIcon: Icon(Icons.history),
        label: '',
      ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.devices_outlined),
          selectedIcon: Icon(Icons.devices),
          label: '',
        ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.supervised_user_circle_outlined),
          selectedIcon: Icon(Icons.supervised_user_circle),
          label: '',
        ),
      const NavigationDestination(
        icon: Icon(Icons.map_outlined),
        selectedIcon: Icon(Icons.map),
        label: '',
      ),
      if (!isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.help_outline),
          selectedIcon: Icon(Icons.help),
          label: '',
        ),
    ];

    // Reset index kalau tab berkurang
    if (_selectedIndex >= pages.length) {
      _selectedIndex = 0;
    }

    return Scaffold(
      appBar: CustomAppBar(title: pageTitles[_selectedIndex]),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        destinations: destinations,
      ),
    );
  }
}
