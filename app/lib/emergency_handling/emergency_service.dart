import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'countdown_manager.dart';
import 'location_service.dart';
import 'sms_service.dart';
import 'firestore_service.dart';
import '../accident_detection/events/event_dispatcher.dart';
import '../accident_detection/engine/detection_engine.dart';
import '../core/severity_engine.dart';
import '../services/voice_alert_service.dart';
import '../services/plus_code_service.dart';
import '../services/live_tracking_service.dart';
import '../services/medical_id_service.dart';
import '../services/auth_service.dart';
import '../services/auto_call_service.dart';

enum EmergencyState { idle, countdown, alerting, completed, beaconing, cancelled }

class EmergencyService {
  final DetectionEngine detectionEngine;
  final CountdownManager _countdownManager;
  final LocationService _locationService;
  final SMSService _smsService;
  final FirestoreService _firestoreService;

  bool _isEmergencyActive = false;
  StreamSubscription? _accidentSub;
  Timer? _cooldownTimer;
  CallMode _pendingCallMode = CallMode.notChosen;

  static const _callStateChannel = EventChannel('com.safepulse/call_state');
  static const _audioChannel = MethodChannel('com.safepulse/audio');
  StreamSubscription? _callStateSub;
  bool _callWasActive = false;
  bool _beaconActive = false;
  int _savedVolume = -1;

  final _stateController = StreamController<EmergencyState>.broadcast();
  Stream<EmergencyState> get stateStream => _stateController.stream;

  Stream<CountdownTick> get countdownTicks => _countdownManager.tickStream;

  EmergencyState _currentState = EmergencyState.idle;
  EmergencyState get currentState => _currentState;

  void setCallMode(CallMode mode) {
    _pendingCallMode = mode;
  }

  EmergencyService({
    required this.detectionEngine,
    CountdownManager? countdownManager,
    LocationService? locationService,
    SMSService? smsService,
    FirestoreService? firestoreService,
  })  : _countdownManager = countdownManager ?? CountdownManager(),
        _locationService = locationService ?? LocationService(),
        _smsService = smsService ?? SMSService(),
        _firestoreService = firestoreService ?? FirestoreService();

  void listen() {
    _accidentSub = detectionEngine.accidentEvents.listen((eventData) {
      if (eventData.type == EngineEvent.accidentDetected) {
        _handleAccidentDetected();
      }
    });
    print('[Emergency] Listening for accident events...');
  }

  void _emitState(EmergencyState state) {
    _currentState = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  List<String> get _emergencyContactNumbers {
    final contacts = MedicalIDService().profile.contacts;
    return contacts
        .where((c) => c.phone.isNotEmpty)
        .map((c) => c.phone)
        .toList();
  }

  Future<void> _handleAccidentDetected() async {
    if (_isEmergencyActive) {
      print('[Emergency] Emergency already active, ignoring duplicate trigger.');
      return;
    }

    _isEmergencyActive = true;
    print('[Emergency] Accident detected event received');

    _emitState(EmergencyState.countdown);
    await VoiceAlertService().announceAccidentDetected();
    bool completed = await _countdownManager.startCountdown();

    if (!completed) {
      print('[Emergency] Flow cancelled by user');
      await VoiceAlertService().stop();
      _isEmergencyActive = false;
      _emitState(EmergencyState.cancelled);
      _cooldownTimer?.cancel();
      _cooldownTimer = Timer(const Duration(seconds: 3), () {
        _emitState(EmergencyState.idle);
      });
      return;
    }

    _emitState(EmergencyState.alerting);

    final position = await _locationService.fetchLocation();

    if (position == null) {
      print('[Error][Emergency] Critical failure: Location unavailable, falling back gracefully.');
    }

    final lat = position?.latitude ?? 0.0;
    final lng = position?.longitude ?? 0.0;
    final confidence = detectionEngine.confidenceScore;

    final severityResult = SeverityEngine.compute(
      peakAccelGs: confidence * 8.0,
      peakGyroRads: confidence * 10.0,
      preImpactSpeedKmh: 0.0,
    );

    final plusCode = PlusCodeService.encode(lat, lng);

    final profile = MedicalIDService().profile;
    final callMode = _pendingCallMode == CallMode.notChosen
        ? CallMode.aiSpeak
        : _pendingCallMode;

    final details = EmergencyDetailsPayload(
      latitude: lat,
      longitude: lng,
      fullName: profile.fullName,
      age: profile.age,
      gender: profile.gender,
      vehicleInfo: profile.vehicleInfo,
      speedKmh: detectionEngine.lastKnownSpeed,
      bloodGroup: profile.bloodGroup,
      conditions: profile.conditions,
      allergies: profile.allergies,
      medications: profile.medications,
      language: profile.language,
    );

    AutoCallService().executeEmergencyCall(
      helplineNumber: profile.effectiveHelpline,
      aiSpeakEnabled: callMode == CallMode.aiSpeak,
      details: details,
    );

    _startCallStateListener();

    final results = await Future.wait([
      _safeSendSMS(lat, lng, confidence),
      _safeStoreIncident(lat, lng, confidence, severityResult, plusCode),
    ]);

    bool smsOk = results[0];
    bool firestoreOk = results[1];

    if (firestoreOk) {
      await VoiceAlertService().announceHelpDispatched();
    }

    if (smsOk || firestoreOk) {
      print('[Emergency] Alert triggered (SMS: $smsOk, Firestore: $firestoreOk)');
    } else {
      print('[Error][Emergency] Both SMS and Firestore failed');
    }

    _emitState(EmergencyState.completed);
    _pendingCallMode = CallMode.notChosen;
    print('[Emergency] Flow completed');

    _cooldownTimer?.cancel();
    _cooldownTimer = Timer(const Duration(minutes: 5), () {
      _isEmergencyActive = false;
      _emitState(EmergencyState.idle);
    });
  }

  void _startCallStateListener() {
    _callWasActive = false;
    _callStateSub?.cancel();
    _callStateSub = _callStateChannel.receiveBroadcastStream().listen((event) {
      final state = event as String;
      debugPrint('[Emergency] Call state: $state');
      if (state == 'offhook' || state == 'ringing') {
        _callWasActive = true;
      } else if (state == 'idle' && _callWasActive) {
        _callWasActive = false;
        _callStateSub?.cancel();
        _callStateSub = null;
        if (_currentState == EmergencyState.completed || _currentState == EmergencyState.alerting) {
          debugPrint('[Emergency] Call ended, transitioning to beacon mode');
          _emitState(EmergencyState.beaconing);
        }
      }
    }, onError: (e) {
      debugPrint('[Emergency] Call state listener error: $e');
    });
  }

  Future<void> activateBeacon() async {
    if (_beaconActive) return;
    _beaconActive = true;

    try {
      final vol = await _audioChannel.invokeMethod<int>('maxVolume');
      _savedVolume = vol ?? -1;
    } catch (e) {
      debugPrint('[Emergency] maxVolume failed: $e');
    }

    try {
      await _audioChannel.invokeMethod('setKeepScreenOn', {'on': true});
    } catch (e) {
      debugPrint('[Emergency] setKeepScreenOn failed: $e');
    }

    try {
      await _audioChannel.invokeMethod('setScreenBrightness', {'brightness': 1.0});
    } catch (e) {
      debugPrint('[Emergency] setScreenBrightness failed: $e');
    }
  }

  Future<void> deactivateBeacon() async {
    _beaconActive = false;

    await VoiceAlertService().stop();

    try {
      await _audioChannel.invokeMethod('setTorchMode', {'on': false});
    } catch (_) {}

    if (_savedVolume >= 0) {
      try {
        await _audioChannel.invokeMethod('restoreVolume', {'volume': _savedVolume});
      } catch (_) {}
      _savedVolume = -1;
    }

    try {
      await _audioChannel.invokeMethod('setScreenBrightness', {'brightness': -1.0});
    } catch (_) {}

    try {
      await _audioChannel.invokeMethod('setKeepScreenOn', {'on': false});
    } catch (_) {}

    _emitState(EmergencyState.completed);
  }

  Future<void> toggleTorch(bool on) async {
    try {
      await _audioChannel.invokeMethod('setTorchMode', {'on': on});
    } catch (_) {}
  }

  Future<bool> _safeSendSMS(double lat, double lng, double confidence) async {
    try {
      final contacts = _emergencyContactNumbers;
      if (contacts.isEmpty) {
        print('[Warning][Emergency] No emergency contacts configured');
        return false;
      }
      await _smsService.sendEmergencySMS(
        contacts: contacts,
        latitude: lat,
        longitude: lng,
        confidenceScore: confidence,
      );
      return true;
    } catch (e) {
      print('[Error][Emergency] SMS dispatch failed: $e');
      return false;
    }
  }

  Future<bool> _safeStoreIncident(
      double lat, double lng, double confidence,
      SeverityResult severityResult, String plusCode) async {
    try {
      final docId = await _firestoreService.storeIncident(
        latitude: lat,
        longitude: lng,
        confidenceScore: confidence,
        severity: severityResult.label,
        severityScore: severityResult.score,
        plusCode: plusCode,
        victimUid: AuthService().uid,
      );
      if (docId != null) {
        LiveTrackingService().startTracking(docId);
      }
      return docId != null;
    } catch (e) {
      print('[Error][Emergency] Firestore store failed: $e');
      return false;
    }
  }

  void skipCountdown() {
    if (_currentState == EmergencyState.countdown) {
      _countdownManager.forceComplete();
    }
  }

  void cancelEmergency() {
    if (_currentState == EmergencyState.countdown) {
      _countdownManager.cancel();
    } else if (_currentState == EmergencyState.beaconing) {
      deactivateBeacon().then((_) {
        _cooldownTimer?.cancel();
        _isEmergencyActive = false;
        _emitState(EmergencyState.idle);
      });
    } else if (_currentState == EmergencyState.alerting || _currentState == EmergencyState.completed) {
      _callStateSub?.cancel();
      _callStateSub = null;
      _cooldownTimer?.cancel();
      _isEmergencyActive = false;
      _emitState(EmergencyState.idle);
    }
  }

  void dispose() {
    _accidentSub?.cancel();
    _callStateSub?.cancel();
    _cooldownTimer?.cancel();
    _countdownManager.dispose();
    _stateController.close();
  }
}
