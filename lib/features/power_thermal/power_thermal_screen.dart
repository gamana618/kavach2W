import 'package:flutter/material.dart';
import 'power_thermal_service.dart';

class PowerThermalScreen extends StatefulWidget {
  const PowerThermalScreen({super.key});

  @override
  State<PowerThermalScreen> createState() => _PowerThermalScreenState();
}

class _PowerThermalScreenState extends State<PowerThermalScreen> {
  final PowerThermalService _service = PowerThermalService();

  double _batteryPercent = 80;
  double _temperatureC = 34.0;
  bool _isCharging = false;
  String? _lastPingLog;

  Future<void> _syncDeviceBattery() async {
    final level = await _service.getDeviceBatteryLevel();
    final charging = await _service.isDeviceCharging();
    if (!mounted) return;
    setState(() {
      _batteryPercent = level.toDouble();
      _isCharging = charging;
    });
  }

  void _sendLastKnownPing() {
    setState(() {
      _lastPingLog =
          'Attempted ping at ${DateTime.now().toIso8601String()} (Simulated GPS: 16.4632, 80.5064) — delivery depends on active power & network.';
    });
  }

  Color _modeColor(PowerMode mode) {
    switch (mode) {
      case PowerMode.normal:
        return Colors.greenAccent;
      case PowerMode.survival:
        return Colors.orangeAccent;
      case PowerMode.critical:
        return Colors.redAccent;
      case PowerMode.off:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _service.evaluate(
      batteryPercent: _batteryPercent.round(),
      isCharging: _isCharging,
      temperatureCelsius: _temperatureC,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Battery & Thermal Manager'),
        actions: [
          IconButton(
            tooltip: 'Read real device battery',
            icon: const Icon(Icons.sync),
            onPressed: _syncDeviceBattery,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF161B22),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _modeColor(status.mode)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MODE: ${status.mode.name.toUpperCase()}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _modeColor(status.mode),
                  ),
                ),
                const SizedBox(height: 6),
                Text(status.summary),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: const Color(0xFF161B22),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Simulated Battery: ${status.batteryPercent}%',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Slider(
                    value: _batteryPercent,
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '${status.batteryPercent}%',
                    onChanged: (v) => setState(() => _batteryPercent = v),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Simulated Device Temp: ${_temperatureC.toStringAsFixed(1)} °C',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Slider(
                    value: _temperatureC,
                    min: 25,
                    max: 48,
                    divisions: 23,
                    label: '${_temperatureC.toStringAsFixed(0)}°C',
                    onChanged: (v) => setState(() => _temperatureC = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Charging Connected'),
                    value: _isCharging,
                    onChanged: (v) => setState(() => _isCharging = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFF161B22),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active Subsystems',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text('• Microphone analysis: ${status.micEnabled ? "ON" : "PAUSED"}'),
                  Text('• High-freq GPS: ${status.gpsHighFreq ? "ON" : "REDUCED/OFF"}'),
                  Text('• Display policy: ${status.displayDimmed ? "DIMMED / AUDIO-FIRST" : "NORMAL"}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: status.batteryPercent > 0 ? _sendLastKnownPing : null,
            icon: const Icon(Icons.location_on),
            label: const Text('Attempt Last-Known Safe Ping'),
          ),
          if (_lastPingLog != null) ...[
            const SizedBox(height: 10),
            Text(
              _lastPingLog!,
              style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
            ),
          ],
        ],
      ),
    );
  }
}
