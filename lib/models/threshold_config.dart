// models/threshold_config.dart
class ThresholdConfig {
  // Suhu Udara
  final double? minTemperature;
  final double? maxTemperature;

  // Suhu Air
  final double? minWaterTemperature;
  final double? maxWaterTemperature;

  // Kelembapan
  final double? minHumidity;
  final double? maxHumidity;

  // pH
  final double? minPh;
  final double? maxPh;

  // TDS
  final double? minTds;
  final double? maxTds;

  // Turbidity
  final double? minTurbidity;
  final double? maxTurbidity;

  // BARU: Cooldown alert dalam menit
  final int? alertCooldownMinutes;

  ThresholdConfig({
    this.minTemperature,
    this.maxTemperature,
    this.minWaterTemperature,
    this.maxWaterTemperature,
    this.minHumidity,
    this.maxHumidity,
    this.minPh,
    this.maxPh,
    this.minTds,
    this.maxTds,
    this.minTurbidity,
    this.maxTurbidity,
    this.alertCooldownMinutes,
  });

  factory ThresholdConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return ThresholdConfig();
    return ThresholdConfig(
      minTemperature: (map['minTemperature'] as num?)?.toDouble(),
      maxTemperature: (map['maxTemperature'] as num?)?.toDouble(),
      minWaterTemperature: (map['minWaterTemperature'] as num?)?.toDouble(),
      maxWaterTemperature: (map['maxWaterTemperature'] as num?)?.toDouble(),
      minHumidity: (map['minHumidity'] as num?)?.toDouble(),
      maxHumidity: (map['maxHumidity'] as num?)?.toDouble(),
      minPh: (map['minPh'] as num?)?.toDouble(),
      maxPh: (map['maxPh'] as num?)?.toDouble(),
      minTds: (map['minTds'] as num?)?.toDouble(),
      maxTds: (map['maxTds'] as num?)?.toDouble(),
      minTurbidity: (map['minTurbidity'] as num?)?.toDouble(),
      maxTurbidity: (map['maxTurbidity'] as num?)?.toDouble(),
      alertCooldownMinutes: (map['alertCooldownMinutes'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (minTemperature != null) 'minTemperature': minTemperature,
      if (maxTemperature != null) 'maxTemperature': maxTemperature,
      if (minWaterTemperature != null)
        'minWaterTemperature': minWaterTemperature,
      if (maxWaterTemperature != null)
        'maxWaterTemperature': maxWaterTemperature,
      if (minHumidity != null) 'minHumidity': minHumidity,
      if (maxHumidity != null) 'maxHumidity': maxHumidity,
      if (minPh != null) 'minPh': minPh,
      if (maxPh != null) 'maxPh': maxPh,
      if (minTds != null) 'minTds': minTds,
      if (maxTds != null) 'maxTds': maxTds,
      if (minTurbidity != null) 'minTurbidity': minTurbidity,
      if (maxTurbidity != null) 'maxTurbidity': maxTurbidity,
      if (alertCooldownMinutes != null)
        'alertCooldownMinutes': alertCooldownMinutes,
    };
  }

  // Helper methods
  bool isAirTemperatureOutOfRange(double value) {
    return (minTemperature != null && value < minTemperature!) ||
        (maxTemperature != null && value > maxTemperature!);
  }

  bool isWaterTemperatureOutOfRange(double value) {
    return (minWaterTemperature != null && value < minWaterTemperature!) ||
        (maxWaterTemperature != null && value > maxWaterTemperature!);
  }

  bool isHumidityOutOfRange(double value) {
    return (minHumidity != null && value < minHumidity!) ||
        (maxHumidity != null && value > maxHumidity!);
  }

  bool isPhOutOfRange(double value) {
    return (minPh != null && value < minPh!) ||
        (maxPh != null && value > maxPh!);
  }

  bool isTdsOutOfRange(double value) {
    return (minTds != null && value < minTds!) ||
        (maxTds != null && value > maxTds!);
  }

  bool isTurbidityOutOfRange(double value) {
    return (minTurbidity != null && value < minTurbidity!) ||
        (maxTurbidity != null && value > maxTurbidity!);
  }
}
