import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'geohash_service.dart';
import 'radius_search_engine.dart';

class LocationIndexService {
  FirebaseFirestore? get _firestore {
    try {
      if (Firebase.apps.isNotEmpty) {
        return FirebaseFirestore.instance;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> registerHelper(String uid, String name, String phone) async {
    final firestore = _firestore;
    if (firestore == null) return false;
    try {
      await firestore.collection('helpers').doc(uid).set({
        'name': name,
        'phone': phone,
        'status': 'OFFLINE',
        'latitude': 0.0,
        'longitude': 0.0,
        'geohash': '',
        'reputationScore': 0.0,
        'activeMissionId': null,
        'registeredAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      print('[LocationIndex] Register failed: $e');
      return false;
    }
  }

  Future<bool> updatePresence(String uid, double lat, double lng, String status) async {
    final firestore = _firestore;
    if (firestore == null) return false;
    try {
      final geohash = GeohashService.encode(lat, lng, precision: 9);
      await firestore.collection('helpers').doc(uid).set({
        'latitude': lat,
        'longitude': lng,
        'status': status,
        'geohash': geohash,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      print('[LocationIndex] Update presence failed: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchNearestHelpers(double lat, double lng, double radiusMeters) async {
    final firestore = _firestore;
    if (firestore == null) return [];
    try {
      final precision = _geohashPrecisionForRadius(radiusMeters);
      final centerHash = GeohashService.encode(lat, lng, precision: precision);

      final snapshot = await firestore
          .collection('helpers')
          .where('status', isEqualTo: 'ONLINE')
          .where('geohash', isGreaterThanOrEqualTo: centerHash)
          .where('geohash', isLessThan: '${centerHash}~')
          .get();

      final helpers = snapshot.docs
          .map((doc) {
            final data = doc.data();
            return {
              'uid': doc.id,
              'lat': data['latitude'] as double? ?? 0.0,
              'lng': data['longitude'] as double? ?? 0.0,
              ...data,
            };
          })
          .toList();

      return RadiusSearchEngine.findUsersWithinRadius(
        helpers,
        lat,
        lng,
        radiusMeters,
      );
    } catch (e) {
      print('[LocationIndex] Fetch nearest helpers failed: $e');
      return [];
    }
  }

  int _geohashPrecisionForRadius(double radiusMeters) {
    if (radiusMeters <= 50) return 7;
    if (radiusMeters <= 200) return 6;
    if (radiusMeters <= 1000) return 5;
    return 4;
  }
}
