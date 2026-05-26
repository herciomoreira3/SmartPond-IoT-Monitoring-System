import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SensorData {
  final double? temperature; // Suhu Udara
  final double? humidity;
  final double? ph;
  final double? tds;
  final double? turbidity;
  final double? wTemperature; // Suhu Air (Water Temperature) - BARU
  final String? deviceId;
  final String? deviceName;
  final bool? active;

  SensorData({
    this.temperature,
    this.humidity,
    this.ph,
    this.tds,
    this.turbidity,
    this.wTemperature,
    this.deviceId,
    this.deviceName,
    this.active,
  });

  factory SensorData.fromJson(String rawPayload) {
    if (kDebugMode) print('RAW MQTT PAYLOAD: $rawPayload');

    try {
      final Map<String, dynamic> json = jsonDecode(rawPayload);

      return SensorData(
        temperature: (json['temperature'] as num?)?.toDouble(),
        humidity: (json['humidity'] as num?)?.toDouble(),
        ph: (json['ph'] as num?)?.toDouble(),
        tds: (json['tds'] as num?)?.toDouble(),
        turbidity: (json['turbidity'] as num?)?.toDouble(),
        wTemperature: (json['w_temperature'] as num?)?.toDouble(), // BARU
        deviceId: json['device_id'] as String?,
        deviceName: json['name'] as String?,
        active: json['active'] == true || json['active'] == 'true',
      );
    } catch (e) {
      if (kDebugMode) print('Parse error: $e');
      rethrow;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'device_id': deviceId,
      'name': deviceName,
      'temperature': temperature,
      'humidity': humidity,
      'ph': ph,
      'tds': tds,
      'turbidity': turbidity,
      'w_temperature': wTemperature, // BARU: simpan ke Firestore
      'active': active,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  String toDisplayString() {
    final tempAir = temperature?.toStringAsFixed(1) ?? '-';
    final hum = humidity?.toStringAsFixed(1) ?? '-';
    final wTemp = wTemperature?.toStringAsFixed(1) ?? '-';
    final phVal = ph?.toStringAsFixed(1) ?? '-';
    final tdsVal = tds?.toStringAsFixed(1) ?? '-';
    final turb = turbidity?.toStringAsFixed(1) ?? '-';
    final name = deviceName ?? 'Unknown Device';
    final status = active == true ? 'Active' : 'Inactive';

    return '$name ($status)\n'
        'Temp (Udara): $tempAir°C | Hum: $hum%\n'
        'Temp (Air): $wTemp°C\n'
        'pH: $phVal | TDS: $tdsVal ppm\n'
        'Turbidity: $turb NTU';
  }
}
