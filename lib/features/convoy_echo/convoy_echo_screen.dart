import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/hazard_models.dart';
import 'convoy_echo_service.dart';

class ConvoyEchoScreen extends StatefulWidget {
  const ConvoyEchoScreen({super.key});

  @override
  State<ConvoyEchoScreen> createState() => _ConvoyEchoScreenState();
}

class _ConvoyEchoScreenState extends State<ConvoyEchoScreen> {
  final ConvoyEchoService _service = ConvoyEchoService(useFirestore: true);
  StreamSubscription<List<HazardReport>>? _hazardsSub;
  late List<HazardReport> _hazards;

  @override
  void initState() {
    super.initState();
    _hazards = _service.getActiveHazards();
    _hazardsSub = _service.hazardsStream.listen((updated) {
      if (!mounted) return;
      setState(() => _hazards = updated);
    });
  }

  @override
  void dispose() {
    _hazardsSub?.cancel();
    _service.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() => _hazards = _service.getActiveHazards());
  }

  Future<void> _addQuickReport(HazardType type, String desc) async {
    await _service.reportHazard(
      type: type,
      latitude: 16.4710,
      longitude: 80.5120,
      description: desc,
      source: _service.isCloudConnected ? 'Cloud' : 'Cached',
    );
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reported: $desc (corroborated if nearby)')),
    );
  }

  void _simulateBle() {
    final relay = _service.simulateIncomingBleRelay();
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.amber.shade800,
        content: Text('BLE Relay Received: ${relay.description}'),
      ),
    );
  }

  Color _sourceColor(String source) {
    switch (source) {
      case 'BLE':
        return Colors.cyanAccent;
      case 'Cloud':
        return Colors.amberAccent;
      default:
        return Colors.greenAccent;
    }
  }

  String _formatAge(DateTime ts) {
    final diff = DateTime.now().difference(ts);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final live = _service.isCloudConnected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Convoy Echo Feed'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                live ? Icons.cloud_done : Icons.cloud_off,
                size: 16,
                color: live ? Colors.greenAccent : Colors.orangeAccent,
              ),
              label: Text(
                live ? 'LIVE' : 'OFFLINE',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _simulateBle,
                  icon: const Icon(Icons.bluetooth_searching),
                  label: const Text('Simulate BLE Relay'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addQuickReport(
                    HazardType.pothole,
                    'New pothole ahead',
                  ),
                  icon: const Icon(Icons.report_problem),
                  label: const Text('Report Pothole'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addQuickReport(
                    HazardType.unlitCrossing,
                    'Unlit pedestrian crossing',
                  ),
                  icon: const Icon(Icons.directions_walk),
                  label: const Text('Report Crossing'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _hazards.length,
              itemBuilder: (context, index) {
                final h = _hazards[index];
                return Card(
                  color: const Color(0xFF161B22),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(
                      h.isPermanent ? Icons.verified : Icons.warning_amber,
                      color: _sourceColor(h.source),
                    ),
                    title: Text(h.description),
                    subtitle: Text(
                      '${h.type.name.toUpperCase()} •${_formatAge(h.timestamp)} • '
                      'Confidence: ${(h.confidence * 100).round()}% • '
                      '${h.isPermanent ? "Permanent" : "Expires in 6h"}',
                    ),
                    trailing: Chip(
                      label: Text(
                        h.source,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
