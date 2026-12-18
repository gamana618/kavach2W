import 'package:battery_plus/battery_plus.dart';

enum PowerMode {
  normal, // > 20%
  survival, // 6 - 20%
  critical, // 1 - 5% (attempts last-known safe ping)
  off, // 0%
}

class PowerThermalStatus {
  final int batteryPercent;
  final bool isCharging;
  final double temperatureCelsius;
  final PowerMode mode;
  final bool micEnabled;
  final bool gpsHighFreq;
  final bool displayDimmed;
  final String summary;

  const PowerThermalStatus({
    required this.batteryPercent,
    required this.isCharging,
    required this.temperatureCelsius,
    required this.mode,
    required this.micEnabled,
    required this.gpsHighFreq,
    required this.displayDimmed,
    required this.summary,
  });
}

class PowerThermalService {
  final Battery _battery = Battery();

  Future<int> getDeviceBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return 85;
    }
  }

  Future<bool> isDeviceCharging() async {
    try {
      final state = await _battery.batteryState;
      return state == BatteryState.charging || state == BatteryState.full;
    } catch (_) {
      return false;
    }
  }

  PowerThermalStatus evaluate({
    required int batteryPercent,
    required bool isCharging,
    required double temperatureCelsius,
  }) {
    final isHot = temperatureCelsius >= 41.0;

    if (batteryPercent <= 0) {
      return PowerThermalStatus(
        batteryPercent: 0,
        isCharging: false,
        temperatureCelsius: temperatureCelsius,
        mode: PowerMode.off,
        micEnabled: false,
        gpsHighFreq: false,
        displayDimmed: true,
        summary:
            'Phone off (0%): App, GPS, IMU, BLE & ping stop. Only passive reflective accessories and other active users remain.',
      );
    }

    if (batteryPercent <= 5) {
      return PowerThermalStatus(
        batteryPercent: batteryPercent,
        isCharging: isCharging,
        temperatureCelsius: temperatureCelsius,
        mode: PowerMode.critical,
        micEnabled: false,
        gpsHighFreq: false,
        displayDimmed: true,
        summary:
            'Critical (≤5%): Attempting Last-Known Safe Ping with timestamp & location while power/network allow.',
      );
    }

    if (batteryPercent <= 20) {
      return PowerThermalStatus(
        batteryPercent: batteryPercent,
        isCharging: isCharging,
        temperatureCelsius: temperatureCelsius,
        mode: PowerMode.survival,
        micEnabled: false,
        gpsHighFreq: false,
        displayDimmed: true,
        summary:
            'Low-Power Survival (≤20%): Mic paused, reduced GPS/IMU sampling, audio-focused alerts.',
      );
    }

    return PowerThermalStatus(
      batteryPercent: batteryPercent,
      isCharging: isCharging,
      temperatureCelsius: temperatureCelsius,
      mode: PowerMode.normal,
      micEnabled: !isHot,
      gpsHighFreq: !isHot,
      displayDimmed: isHot,
      summary: isHot
          ? 'Thermal Protection (${temperatureCelsius.toStringAsFixed(1)}°C): CPU load reduced, display dimmed, audio-focused alerts.'
          : isCharging
              ? 'Normal Mode (Charging): Session preserved across short interruptions; monitoring audio interference.'
              : 'Normal Mode (>20%): Full selected safety functions active.',
    );
  }
}
