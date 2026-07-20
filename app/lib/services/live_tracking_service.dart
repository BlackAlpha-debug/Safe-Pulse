import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../emergency_handling/firestore_service.dart';

class LiveTrackingService {
  static final LiveTrackingService _instance = LiveTrackingService._internal();
  factory LiveTrackingService() => _instance;
  LiveTrackingService._internal();

  static const Duration _updateInterval = Duration(seconds: 10);

  final FirestoreService _firestoreService = FirestoreService();
  Timer? _timer;
  String? _activeIncidentId;
  bool _tracking = false;

  bool get isTracking => _tracking;

  void startTracking(String incidentId) {
    if (_tracking) return;

    _activeIncidentId = incidentId;
    _tracking = true;

    debugPrint('[LiveTracking] Started for incident: $incidentId');

    _sendLocationUpdate();

    _timer = Timer.periodic(_updateInterval, (_) {
      if (!_tracking) return;
      _sendLocationUpdate();
    });
  }

  Future<void> stopTracking() async {
    if (!_tracking || _activeIncidentId == null) return;

    _tracking = false;
    _timer?.cancel();
    _timer = null;

    final id = _activeIncidentId!;
    _activeIncidentId = null;

    try {
      await _firestoreService.stopTracking(incidentId: id);
      debugPrint('[LiveTracking] Stopped tracking for: $id');
    } catch (e) {
      debugPrint('[LiveTracking] Stop tracking failed (non-fatal): $e');
    }
  }

  Future<void> _sendLocationUpdate() async {
    if (!_tracking || _activeIncidentId == null) return;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      await _firestoreService.updateVictimLocation(
        incidentId: _activeIncidentId!,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );

      debugPrint(
        '[LiveTracking] Updated location via Firestore: ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}',
      );
    } catch (e) {
      debugPrint('[LiveTracking] Location update failed (non-fatal): $e');
    }
  }
}
