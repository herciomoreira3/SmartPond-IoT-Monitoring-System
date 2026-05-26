// lib/services/auth_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // User yang sedang login
  static User? get currentUser => _auth.currentUser;

  // UID user saat ini
  static String? get currentUid => _auth.currentUser?.uid;

  // Stream role user secara real-time (dipakai di HomeScreen)
  static Stream<String?> userRoleStream() {
    final uid = currentUid;
    if (uid == null) {
      return Stream.value(null);
    }

    return _firestore.collection('users').doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final data = snapshot.data() as Map<String, dynamic>?;
      return data?['role'] as String?;
    });
  }

  // Ambil role sekali saja (bisa dipakai di tempat lain)
  static Future<String> getCurrentRole() async {
    final uid = currentUid;
    if (uid == null) return 'guest';

    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) return 'user';

    final data = doc.data() as Map<String, dynamic>?;
    return data?['role'] as String? ?? 'user';
  }

  // Cek apakah user adalah admin
  static Future<bool> isAdmin() async {
    return await getCurrentRole() == 'admin';
  }

  // Logout (bisa dipanggil dari CustomAppBar atau tempat lain)
  static Future<void> signOut() async {
    await _auth.signOut();
  }
}
