enum HazardType {
  pothole,
  flooding,
  unlitCrossing,
  blindCurve,
  wrongSide,
  suddenBraking,
}

enum PlacementMode {
  handlebar,
  pocket,
  tankBag,
  helmetBt,
}

enum AppLanguage {
  en,
  te,
  hi,
}

enum RiskLevel {
  low,
  moderate,
  high,
}

class HazardReport {
  final String id;
  final HazardType type;
  final double latitude;
  final double longitude;
  final String description;
  final DateTime timestamp;
  final String source; // 'BLE' | 'Cloud' | 'Cached'
  final double confidence; // 0.0 - 1.0
  final bool isPermanent;

  const HazardReport({
    required this.id,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.description,
    required this.timestamp,
    required this.source,
    this.confidence = 0.7,
    this.isPermanent = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type.name,
        'latitude': latitude,
        'longitude': longitude,
        'description': description,
        'timestamp': timestamp.toIso8601String(),
        'source': source,
        'confidence': confidence,
        'isPermanent': isPermanent,
      };

  factory HazardReport.fromMap(Map<String, dynamic> map) => HazardReport(
        id: map['id'] ?? '',
        type: HazardType.values.firstWhere(
          (e) => e.name == map['type'],
          orElse: () => HazardType.pothole,
        ),
        latitude: (map['latitude'] ?? 0.0).toDouble(),
        longitude: (map['longitude'] ?? 0.0).toDouble(),
        description: map['description'] ?? '',
        timestamp: DateTime.tryParse(map['timestamp'] ?? '') ?? DateTime.now(),
        source: map['source'] ?? 'Cloud',
        confidence: (map['confidence'] ?? 0.7).toDouble(),
        isPermanent: map['isPermanent'] ?? false,
      );
}

class ThreatTrack {
  final String zone; // 'rear' | 'rear-left' | 'rear-right'
  final double distanceMeters;
  final double closingSpeedMps;
  final double confidence;
  final bool isSimulated;

  const ThreatTrack({
    required this.zone,
    required this.distanceMeters,
    required this.closingSpeedMps,
    required this.confidence,
    this.isSimulated = true,
  });

  double? get ttcSeconds =>
      closingSpeedMps > 0.1 ? distanceMeters / closingSpeedMps : null;
}

class RiskResult {
  final RiskLevel level;
  final int advisoryMinKmph;
  final int advisoryMaxKmph;
  final int? legalLimitKmph;
  final List<String> reasons;

  const RiskResult({
    required this.level,
    required this.advisoryMinKmph,
    required this.advisoryMaxKmph,
    this.legalLimitKmph,
    required this.reasons,
  });
}
