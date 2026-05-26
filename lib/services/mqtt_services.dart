import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'firebase_services.dart';
import '../models/sensor_data.dart';

class MqttServices {
  static MqttServerClient? _client;
  static String? _currentConfigId;

  static final ValueNotifier<bool> connectionStatusNotifier =
      ValueNotifier<bool>(false);

  // Cooldown for alerts (per parameter per device)
  static final Map<String, DateTime> _cooldown = {};

  // Exponential backoff reconnect
  static int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  static const Duration _baseBackoff = Duration(seconds: 5);

  static Future<bool> connect() async {
    final config = await FirebaseServices.getActiveMqttConfig();
    if (config == null) {
      if (kDebugMode) print('No active MQTT config found');
      return false;
    }

    final broker = config['broker'] as String;
    final port = config['port'] as int;
    final topic = config['activeTopic'] as String;
    final configId = config['id'] as String;

    // Avoid reconnect if already connected to the same config
    if (_client != null &&
        _client!.connectionStatus?.state == MqttConnectionState.connected &&
        _currentConfigId == configId) {
      if (kDebugMode) print('Already connected to config: $configId');
      connectionStatusNotifier.value = true;
      return true;
    }

    await disconnect();

    final clientId =
        'smartpond_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';

    _client = MqttServerClient.withPort(broker, clientId, port);
    _client!.keepAlivePeriod = 60;
    _client!.logging(on: kDebugMode);
    _client!.onDisconnected = _onDisconnected;
    _client!.onConnected = _onConnected;

    if (port == 8883) {
      _client!.secure = true;
      _client!.securityContext = SecurityContext.defaultContext;
    }

    try {
      if (kDebugMode) print('Connecting to MQTT: $broker:$port, topic: $topic');

      final status = await _client!.connect(
        config['username'] as String?,
        config['password'] as String?,
      );

      if (status?.state != MqttConnectionState.connected) {
        if (kDebugMode) print('Connection failed: ${status?.returnCode}');
        return false;
      }

      _currentConfigId = configId;
      _reconnectAttempts = 0;
      connectionStatusNotifier.value = true;
      await FirebaseServices.setConnectionStatus(true);
      if (kDebugMode) print('MQTT connected successfully to config: $configId');

      _client!.updates!.listen((events) async {
        try {
          final msg = events.first.payload as MqttPublishMessage;
          final payload = MqttPublishPayload.bytesToStringAsString(
            msg.payload.message,
          );
          if (kDebugMode) print('MQTT received payload: $payload');

          final sensor = SensorData.fromJson(payload);
          final deviceId = sensor.deviceId;

          if (deviceId == null || deviceId.isEmpty) {
            if (kDebugMode) print('Invalid deviceId in payload');
            return;
          }

          // Update device real-time
          await FirebaseServices.devicesCollection.doc(deviceId).set({
            'device_id': deviceId,
            'name': sensor.deviceName ?? 'Device $deviceId',
            'temperature': sensor.temperature,
            'humidity': sensor.humidity,
            'ph': sensor.ph,
            'tds': sensor.tds,
            'turbidity': sensor.turbidity,
            'w_temperature': sensor.wTemperature,
            'active': sensor.active ?? true,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          // Save history
          await FirebaseServices.historyCollection.add({
            'deviceId': deviceId,
            'deviceName': sensor.deviceName ?? 'Device $deviceId',
            'temperature': sensor.temperature,
            'humidity': sensor.humidity,
            'ph': sensor.ph,
            'tds': sensor.tds,
            'turbidity': sensor.turbidity,
            'w_temperature': sensor.wTemperature,
            'timestamp': FieldValue.serverTimestamp(),
          });

          if (kDebugMode) {
            print('Updated device $deviceId & saved history successfully');
          }

          // ================= ALERT CHECK =================
          final threshold = await FirebaseServices.getCurrentThreshold();
          final int cooldownMinutes = threshold.alertCooldownMinutes ?? 5;

          final airTemp = sensor.temperature?.toDouble() ?? 0.0;
          final waterTemp = sensor.wTemperature?.toDouble() ?? 0.0;
          final humidity = sensor.humidity?.toDouble() ?? 0.0;
          final ph = sensor.ph?.toDouble() ?? 0.0;
          final tds = sensor.tds?.toDouble() ?? 0.0;
          final turbidity = sensor.turbidity?.toDouble() ?? 0.0;

          final deviceName = sensor.deviceName ?? 'Device $deviceId';

          Future<void> checkAndAlert({
            required double value,
            required double? minThresh,
            required double? maxThresh,
            required String paramName,
            required String unit,
          }) async {
            if ((minThresh != null && value <= minThresh) ||
                (maxThresh != null && value >= maxThresh)) {
              final key = '$paramName-$deviceId';
              final now = DateTime.now();

              if (!_cooldown.containsKey(key) ||
                  now.difference(_cooldown[key]!).inMinutes >=
                      cooldownMinutes) {
                String direction = value >= (maxThresh ?? value + 1)
                    ? 'exceeds'
                    : 'below';
                String msg =
                    '$paramName $direction threshold: ${value.toStringAsFixed(1)}$unit (limit: ${minThresh ?? "-"}-${maxThresh ?? "-"}$unit)';

                await _pushAlert(deviceId, deviceName, msg);
                _cooldown[key] = now;
                if (kDebugMode) print('✅ ALERT TRIGGERED: $msg');
              } else {
                if (kDebugMode)
                  print(
                    'Cooldown active for $paramName-$deviceId ($cooldownMinutes minutes)',
                  );
              }
            }
          }

          await Future.wait([
            checkAndAlert(
              value: airTemp,
              minThresh: threshold.minTemperature,
              maxThresh: threshold.maxTemperature,
              paramName: 'Air Temperature',
              unit: '°C',
            ),
            checkAndAlert(
              value: waterTemp,
              minThresh: threshold.minWaterTemperature,
              maxThresh: threshold.maxWaterTemperature,
              paramName: 'Water Temperature',
              unit: '°C',
            ),
            checkAndAlert(
              value: humidity,
              minThresh: threshold.minHumidity,
              maxThresh: threshold.maxHumidity,
              paramName: 'Humidity',
              unit: '%',
            ),
            checkAndAlert(
              value: ph,
              minThresh: threshold.minPh,
              maxThresh: threshold.maxPh,
              paramName: 'pH',
              unit: '',
            ),
            checkAndAlert(
              value: tds,
              minThresh: threshold.minTds,
              maxThresh: threshold.maxTds,
              paramName: 'TDS',
              unit: 'ppm',
            ),
            checkAndAlert(
              value: turbidity,
              minThresh: threshold.minTurbidity,
              maxThresh: threshold.maxTurbidity,
              paramName: 'Turbidity',
              unit: 'NTU',
            ),
          ]);
        } catch (e) {
          if (kDebugMode) print('Payload processing error: $e');
        }
      });

      if (topic.isNotEmpty) {
        _client!.subscribe(topic, MqttQos.atLeastOnce);
        if (kDebugMode) print('Subscribed to topic: $topic');
      }

      return true;
    } catch (e) {
      if (kDebugMode) print('MQTT connect error: $e');
      return false;
    }
  }

  static void _onConnected() {
    if (kDebugMode) print('MQTT client connected callback');
  }

  static void _onDisconnected() {
    if (kDebugMode) print('MQTT disconnected');
    connectionStatusNotifier.value = false;
    FirebaseServices.setConnectionStatus(false);

    if (_currentConfigId == null ||
        _reconnectAttempts >= _maxReconnectAttempts) {
      if (kDebugMode)
        print('Max reconnect attempts reached or no config. Stopping.');
      return;
    }

    _reconnectAttempts++;
    final delay = _baseBackoff * pow(2, _reconnectAttempts - 1).toInt();
    if (kDebugMode)
      print(
        'Reconnecting in ${delay.inSeconds}s (attempt $_reconnectAttempts)',
      );

    Future.delayed(delay, () {
      if (_currentConfigId != null) {
        connect();
      }
    });
  }

  static Future<void> disconnect() async {
    if (_client != null) {
      if (kDebugMode) print('Disconnecting MQTT client');
      _client!.disconnect();
      _client = null;
    }
    _currentConfigId = null;
    _reconnectAttempts = 0;
    connectionStatusNotifier.value = false;
    await FirebaseServices.setConnectionStatus(false);
  }

  // === PUSH ALERT + TARGETED ONESIGNAL NOTIFICATION ===
  static Future<void> _pushAlert(
    String deviceId,
    String deviceName,
    String message,
  ) async {
    try {
      // 1. Simpan alert ke Firestore
      await FirebaseServices.alertsCollection.add({
        'deviceId': deviceId,
        'deviceName': deviceName,
        'message': message,
        'read': false,
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (kDebugMode) print('✅ Alert pushed to Firestore: $message');

      // 2. Ambil daftar user yang berhak menerima notifikasi
      //    - User yang sudah di-assign (allowedUsers)
      //    - Semua user dengan role 'admin'

      final deviceSnap = await FirebaseServices.devicesCollection
          .doc(deviceId)
          .get();

      if (!deviceSnap.exists) {
        if (kDebugMode) print('Device $deviceId tidak ditemukan, skip push');
        return;
      }

      final deviceData = deviceSnap.data() as Map<String, dynamic>? ?? {};
      final List<String> allowedUsers = List<String>.from(
        deviceData['allowedUsers'] ?? [],
      );

      final adminQuery = await FirebaseServices.usersCollection
          .where('role', isEqualTo: 'admin')
          .get();

      final adminUids = adminQuery.docs.map((doc) => doc.id).toList();

      // Gabungkan dan hilangkan duplikat
      final targetUids = <String>{...allowedUsers, ...adminUids}.toList();

      if (targetUids.isEmpty) {
        if (kDebugMode)
          print(
            'Tidak ada user/admin yang berhak untuk device $deviceId → skip push',
          );
        return;
      }

      // 3. Kirim notifikasi OneSignal hanya ke target user
      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization':
              'os_v2_app_ezvm3mlbfveotemyiyjzbdywx2qc6c6z3f7udkeizsyu7emryj56ulgv26pd6g4cpdoijqj67cmh2533thxtoay6kl4txeyapvzf2bq', // Ganti dengan REST API Key kamu
        },
        body: jsonEncode({
          "app_id": "266acdb1-612d-48e9-9198-4613908f16be", // App ID kamu
          "include_external_user_ids": targetUids,
          "headings": {"en": "⚠️ Alert From $deviceName"},
          "contents": {"en": message},
          "data": {"screen": "alerts"},
          "android_sound": "default",
          "ios_sound": "default",
        }),
      );

      if (response.statusCode == 200) {
        if (kDebugMode)
          print('✅ OneSignal notification sent to ${targetUids.length} users');
      } else {
        if (kDebugMode)
          print('❌ OneSignal error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      if (kDebugMode) print('❌ Error in _pushAlert: $e');
    }
  }
}
