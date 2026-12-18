import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../models/hazard_models.dart';

class ConvoyEchoService {
  final FirebaseFirestore? _firestore;
  final List<HazardReport> _localCache = [];
  final StreamController<HazardReport> _bleAlertController =
      StreamController<HazardReport>.broadcast();
  final StreamController<List<HazardReport>> _hazardsController =
      StreamController<List<HazardReport>>.broadcast();
  StreamSubscription<QuerySnapshot>? _firestoreSub;

  Stream<HazardReport> get bleIncomingAlerts => _bleAlertController.stream;
  Stream<List<HazardReport>> get hazardsStream => _hazardsController.stream;
  bool get isCloudConnected => _firestore != null;

  /// Connects to Firestore only when `useFirestore` is true AND
  /// `Firebase.initializeApp()` has already been called in `main.dart`.
  ConvoyEchoService({bool useFirestore = true})
      : _firestore = (useFirestore && Firebase.apps.isNotEmpty)
            ? FirebaseFirestore.instance
            : null {
    _seedCachedBlackspots();
    if (_firestore != null) {
      _subscribeToCloudHazards();
    }
  }

  /// Pre-loaded offline permanent blackspots + sample temporary reports.
  void _seedCachedBlackspots() {
    _localCache.addAll([
      HazardReport(
        id: 'bs_01',
        type: HazardType.unlitCrossing,
        latitude: 16.4632,
        longitude: 80.5064,
        description: 'Unlit campus crossing (permanent blackspot)',
        timestamp: DateTime.now().subtract(const Duration(days: 12)),
        source: 'Cached',
        confidence: 0.95,
        isPermanent: true,
      ),
      HazardReport(
        id: 'bs_02',
        type: HazardType.blindCurve,
        latitude: 16.4890,
        longitude: 80.5210,
        description: 'Blind curve near highway merge',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        source: 'Cloud',
        confidence: 0.85,
        isPermanent: true,
      ),
      HazardReport(
        id: 'hz_01',
        type: HazardType.pothole,
        latitude: 16.4710,
        longitude: 80.5120,
        description: 'Water-filled pothole reported by 2 riders',
        timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
        source: 'BLE',
        confidence: 0.80,
        isPermanent: false,
      ),
    ]);
  }

  void _subscribeToCloudHazards() {
    final firestore = _firestore;
    if (firestore == null) return;

    _firestoreSub = firestore.collection('hazards').snapshots().listen(
      (snapshot) {
        for (final doc in snapshot.docs) {
          final data = {...doc.data()};
          final rawId = data['id'];
          data['id'] = (rawId is String && rawId.isNotEmpty) ? rawId : doc.id;
          final remote = HazardReport.fromMap(data);
          final idx = _localCache.indexWhere((h) => h.id == remote.id);
          if (idx == -1) {
            _localCache.add(remote);
          } else {
            _localCache[idx] = remote;
          }
        }
        _emitActiveHazards();
      },
      onError: (_) {
        // Keep serving offline cache if network or Firestore rules block reads.
      },
    );
  }

  /// Returns active (non-expired) hazards sorted newest-first.
  /// Temporary reports expire after 6 hours; permanent blackspots stay.
  List<HazardReport> getActiveHazards() {
    final now = DateTime.now();
    _localCache.removeWhere(
      (h) => !h.isPermanent && now.difference(h.timestamp).inHours >= 6,
    );
    final sorted = List<HazardReport>.from(_localCache)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return List.unmodifiable(sorted);
  }

  void _emitActiveHazards() {
    if (!_hazardsController.isClosed) {
      _hazardsController.add(getActiveHazards());
    }
  }

  /// Corroborates an existing nearby report or adds a new one, then syncs to Firestore.
  Future<HazardReport> reportHazard({
    required HazardType type,
    required double latitude,
    required double longitude,
    required String description,
    String source = 'Cloud',
  }) async {
    final existingIdx = _localCache.indexWhere((h) =>
        h.type == type &&
        (h.latitude - latitude).abs() < 0.0015 &&
        (h.longitude - longitude).abs() < 0.0015);

    HazardReport saved;
    if (existingIdx != -1) {
      final old = _localCache[existingIdx];
      saved = HazardReport(
        id: old.id,
        type: old.type,
        latitude: old.latitude,
        longitude: old.longitude,
        description: old.description.contains('(corroborated)')
            ? old.description
            : '${old.description} (corroborated)',
        timestamp: DateTime.now(),
        source: source,
        confidence: (old.confidence + 0.1).clamp(0.0, 1.0),
        isPermanent: old.isPermanent,
      );
      _localCache[existingIdx] = saved;
    } else {
      saved = HazardReport(
        id: 'hz_${DateTime.now().millisecondsSinceEpoch}',
        type: type,
        latitude: latitude,
        longitude: longitude,
        description: description,
        timestamp: DateTime.now(),
        source: source,
        confidence: 0.70,
        isPermanent: false,
      );
      _localCache.insert(0, saved);
    }

    _emitActiveHazards();

    final firestore = _firestore;
    if (firestore != null) {
      try {
        await firestore.collection('hazards').doc(saved.id).set(saved.toMap());
      } catch (_) {
        // Offline — kept safely in _localCache.
      }
    }

    if (!_bleAlertController.isClosed) {
      _bleAlertController.add(saved);
    }
    return saved;
  }

  /// Simulates receiving a nearby BLE Ghost-Light hazard relay packet.
  HazardReport simulateIncomingBleRelay() {
    final relay = HazardReport(
      id: 'ble_${DateTime.now().millisecondsSinceEpoch}',
      type: HazardType.suddenBraking,
      latitude: 16.4750,
      longitude: 80.5155,
      description: 'Ghost-Light: Sudden braking ahead (BLE relay, simulated)',
      timestamp: DateTime.now(),
      source: 'BLE',
      confidence: 0.78,
      isPermanent: false,
    );
    _localCache.insert(0, relay);
    _emitActiveHazards();
    if (!_bleAlertController.isClosed) {
      _bleAlertController.add(relay);
    }
    return relay;
  }

  void dispose() {
    _firestoreSub?.cancel();
    _bleAlertController.close();
    _hazardsController.close();
  }
}
