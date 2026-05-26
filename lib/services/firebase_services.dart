import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:cloudinary_public/cloudinary_public.dart';

import '../models/threshold_config.dart';

class FirebaseServices {
  // ==================== CORE INSTANCES ====================
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // ==================== CLOUDINARY SETUP ====================
  static final CloudinaryPublic cloudinary = CloudinaryPublic(
    'dsvddivhx', // GANTI dengan Cloud Name kamu
    'smartponds_unsigned', // GANTI dengan Unsigned Preset kamu
    cache: false,
  );

  // ==================== HELPER GETTERS ====================
  static User? get currentUser => _auth.currentUser;
  static String? get currentUid => currentUser?.uid;

  // Root document & collections
  static DocumentReference get rootDoc =>
      _firestore.collection('smartponds').doc('main');

  static CollectionReference get mqttConfigsCollection =>
      rootDoc.collection('configs');
  static CollectionReference get devicesCollection =>
      rootDoc.collection('devices');
  static CollectionReference get thresholdCollection =>
      rootDoc.collection('threshold');
  static DocumentReference get thresholdSettingsDoc =>
      thresholdCollection.doc('settings');
  static CollectionReference get alertsCollection =>
      rootDoc.collection('alerts');
  static CollectionReference get historyCollection =>
      rootDoc.collection('history');
  static CollectionReference get mapsCollection => rootDoc.collection('maps');

  static CollectionReference get usersCollection =>
      _firestore.collection('users');
  static DocumentReference userDoc(String uid) => usersCollection.doc(uid);

  // ==================== INITIALIZATION ====================
  static Future<void> initializeAppData() async {
    final snap = await rootDoc.get();
    if (!snap.exists) {
      await rootDoc.set({
        'createdAt': FieldValue.serverTimestamp(),
        'appName': 'SmartPond',
        'version': '1.0',
      });
      if (kDebugMode) print('Root document "main" created');
    }
  }

  // ==================== MQTT CONFIGS ====================
  static Stream<QuerySnapshot> getMqttConfigsStream() {
    return mqttConfigsCollection
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Future<void> addMqttConfig(Map<String, dynamic> data) async {
    data['createdAt'] ??= FieldValue.serverTimestamp();
    await mqttConfigsCollection.add(data);
  }

  static Future<void> updateMqttConfig(
    String configId,
    Map<String, dynamic> updates,
  ) async {
    updates['updatedAt'] = FieldValue.serverTimestamp();
    await mqttConfigsCollection.doc(configId).update(updates);
  }

  static Future<void> deleteMqttConfig(String configId) =>
      mqttConfigsCollection.doc(configId).delete();

  static Future<void> clearActiveMqttConfig() async {
    await rootDoc.update({
      'activeConfigId': FieldValue.delete(),
      'activeConfigName': FieldValue.delete(),
      'activeTopic': FieldValue.delete(),
      'activeConfigUpdatedAt': FieldValue.delete(),
    });
  }

  static Future<void> setActiveMqttConfig({
    required String configId,
    required String configName,
    required String activeTopic,
  }) async {
    await rootDoc.set({
      'activeConfigId': configId,
      'activeConfigName': configName,
      'activeTopic': activeTopic,
      'activeConfigUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> setConnectionStatus(bool connected) async {
    await rootDoc.set({'hasConnection': connected}, SetOptions(merge: true));
  }

  static Future<Map<String, dynamic>?> getActiveMqttConfig() async {
    final snap = await rootDoc.get();
    if (!snap.exists) return null;

    final data = snap.data() as Map<String, dynamic>?;
    if (data == null || data['activeConfigId'] == null) return null;

    final configSnap = await mqttConfigsCollection
        .doc(data['activeConfigId'] as String)
        .get();

    if (!configSnap.exists) {
      await clearActiveMqttConfig();
      return null;
    }

    return {
      'id': data['activeConfigId'],
      'name': data['activeConfigName'],
      'activeTopic': data['activeTopic'],
      ...?configSnap.data() as Map<String, dynamic>?,
    };
  }

  static Stream<DocumentSnapshot> getConfigStatusStream() =>
      rootDoc.snapshots();

  // ==================== MAPS / DEVICE LOCATIONS ====================
  static DocumentReference deviceLocationDoc(String deviceId) =>
      mapsCollection.doc(deviceId);

  static Stream<QuerySnapshot> getDeviceLocationsStream() =>
      mapsCollection.snapshots();

  static Future<void> setDeviceLocation({
    required String deviceId,
    required String deviceName,
    required double latitude,
    required double longitude,
    String? photoUrl,
  }) async {
    final data = {
      'deviceId': deviceId,
      'deviceName': deviceName,
      'latitude': latitude,
      'longitude': longitude,
      'updatedAt': FieldValue.serverTimestamp(),
      if (photoUrl != null && photoUrl.trim().isNotEmpty)
        'photoUrl': photoUrl.trim(),
    };
    await deviceLocationDoc(deviceId).set(data, SetOptions(merge: true));
  }

  static Future<void> deleteDeviceLocation(String deviceId) =>
      deviceLocationDoc(deviceId).delete();

  static Future<String?> uploadDevicePhoto({
    required String deviceId,
    required File photoFile,
  }) async {
    try {
      final response = await cloudinary.uploadFile(
        CloudinaryFile.fromFile(
          photoFile.path,
          resourceType: CloudinaryResourceType.Image,
          folder: 'smartponds/$deviceId',
        ),
      );
      return response.secureUrl;
    } catch (e) {
      if (kDebugMode) print('Cloudinary upload error: $e');
      return null;
    }
  }

  // ==================== THRESHOLD ====================
  static Future<ThresholdConfig> getCurrentThreshold() async {
    try {
      final snap = await thresholdSettingsDoc.get();
      return ThresholdConfig.fromMap(snap.data() as Map<String, dynamic>?);
    } catch (e) {
      if (kDebugMode) print('Error fetching threshold: $e');
      return ThresholdConfig();
    }
  }

  // ==================== USER-DEVICE ACCESS CONTROL ====================
  static Future<void> assignUserToDevice({
    required String deviceId,
    required String userUid,
  }) async {
    await devicesCollection.doc(deviceId).set({
      'allowedUsers': FieldValue.arrayUnion([userUid]),
    }, SetOptions(merge: true));
  }

  static Future<void> removeUserFromDevice({
    required String deviceId,
    required String userUid,
  }) async {
    await devicesCollection.doc(deviceId).set({
      'allowedUsers': FieldValue.arrayRemove([userUid]),
    }, SetOptions(merge: true));
  }

  static Stream<QuerySnapshot> getAccessibleDevicesStream() {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();

    return usersCollection
        .doc(uid)
        .snapshots()
        .asyncMap((userSnap) async {
          final role =
              (userSnap.data() as Map<String, dynamic>?)?['role'] as String? ??
              'user';

          if (role == 'admin') {
            return devicesCollection
                .orderBy('updatedAt', descending: true)
                .snapshots();
          }

          return devicesCollection
              .where('allowedUsers', arrayContains: uid)
              .orderBy('updatedAt', descending: true)
              .snapshots();
        })
        .asyncExpand((stream) => stream);
  }

  // ==================== ALERT ACCESS CONTROL ====================
  /// Stream alerts berdasarkan hak akses
  /// - Admin: semua alert
  /// - User: hanya alert dari device yang diizinkan
  static Stream<QuerySnapshot> getAccessibleAlertsStream({
    bool unreadOnly = false,
    int limit = 200,
  }) {
    final uid = currentUid;
    if (uid == null) return const Stream.empty();

    return usersCollection
        .doc(uid)
        .snapshots()
        .asyncMap((userSnap) async {
          final role =
              (userSnap.data() as Map<String, dynamic>?)?['role'] as String? ??
              'user';

          // Base query
          var query = alertsCollection
              .orderBy('timestamp', descending: true)
              .limit(limit);

          if (unreadOnly) {
            query = query.where('read', isEqualTo: false);
          }

          if (role != 'admin') {
            final allowedDevices = await _getAllowedDeviceIdsForUser(uid);

            if (allowedDevices.isEmpty) {
              return const Stream<QuerySnapshot>.empty();
            }

            // Firestore batas whereIn = 10
            final devicesToQuery = allowedDevices.take(10).toList();

            if (allowedDevices.length > 10 && kDebugMode) {
              print(
                'Warning: User has >10 allowed devices. '
                'Query limited to first 10 (Firestore whereIn limitation)',
              );
            }

            query = query.where('deviceId', whereIn: devicesToQuery);
          }

          return query.snapshots(includeMetadataChanges: true);
        })
        .asyncExpand((stream) => stream);
  }

  /// Helper: Ambil daftar deviceId yang diizinkan untuk user
  static Future<List<String>> _getAllowedDeviceIdsForUser(String uid) async {
    try {
      final snapshot = await devicesCollection
          .where('allowedUsers', arrayContains: uid)
          .get();

      // Kita hanya butuh ID-nya saja → sangat efisien
      return snapshot.docs.map((doc) => doc.id).toList();
    } catch (e) {
      if (kDebugMode) print('Error fetching allowed devices for user $uid: $e');
      return [];
    }
  }
}
