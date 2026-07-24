import 'dart:async';
import '../services/sensor_service.dart';
import '../services/ml_validator.dart';
import '../analyzers/motion_analyzer.dart';
import '../analyzers/orientation_analyzer.dart';
import '../analyzers/inactivity_detector.dart';
import '../events/event_dispatcher.dart';
import '../../context_awareness/speed_monitor.dart';

class DetectionEngine {
  final SensorService _sensorService;
  final MotionAnalyzer _motionAnalyzer;
  final OrientationAnalyzer _orientationAnalyzer;
  final InactivityDetector _inactivityDetector;
  final EventDispatcher _dispatcher;
  final MlValidator _mlValidator;
  final SpeedMonitor _speedMonitor;

  // Configuration
  final double confidenceThreshold;
  final Duration eventCorrelationWindow;

  // Stream subscriptions
  StreamSubscription? _accelSub;
  StreamSubscription? _gyroSub;
  StreamSubscription? _eventSub;

  // State
  bool _isRunning = false;
  bool _isPaused = false;
  bool accidentDetected = false;
  double confidenceScore = 0.0;
  bool _mlValidationInProgress = false;

  // Timestamped event tracking for correlation window
  DateTime? _impactTime;
  DateTime? _orientationTime;
  DateTime? _inactivityTime;

  // Magnitude tracking from analyzer reports
  double _impactMagnitude = 0.0;
  double _orientationMagnitude = 0.0;

  // Last gyroscope reading for ML buffer
  double _lastGyroX = 0.0;
  double _lastGyroY = 0.0;
  double _lastGyroZ = 0.0;

  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  double get lastKnownSpeed => _speedMonitor.lastKnownSpeed;

  Stream<EngineEventData> get accidentEvents => _dispatcher.events;

  DetectionEngine({
    required SensorService sensorService,
    required MotionAnalyzer motionAnalyzer,
    required OrientationAnalyzer orientationAnalyzer,
    required InactivityDetector inactivityDetector,
    required EventDispatcher dispatcher,
    required MlValidator mlValidator,
    required SpeedMonitor speedMonitor,
    this.confidenceThreshold = 0.7,
    this.eventCorrelationWindow = const Duration(seconds: 90),
  })  : _sensorService = sensorService,
        _motionAnalyzer = motionAnalyzer,
        _orientationAnalyzer = orientationAnalyzer,
        _inactivityDetector = inactivityDetector,
        _dispatcher = dispatcher,
        _mlValidator = mlValidator,
        _speedMonitor = speedMonitor;

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _isPaused = false;

    _sensorService.startListening();
    _speedMonitor.start();

    _accelSub = _sensorService.accelerometerStream.listen((event) {
      if (_isPaused) return;
      _motionAnalyzer.analyze(event);
      _inactivityDetector.analyze(event);

      _mlValidator.addReading(
        event.x, event.y, event.z,
        _lastGyroX, _lastGyroY, _lastGyroZ,
        _speedMonitor.lastKnownSpeed,
      );
    });

    _gyroSub = _sensorService.gyroscopeStream.listen((event) {
      if (_isPaused) return;
      _lastGyroX = event.x;
      _lastGyroY = event.y;
      _lastGyroZ = event.z;
      _orientationAnalyzer.analyze(event);
    });

    _eventSub = _dispatcher.events.listen(_onEventDetected);

    print('[Engine] Accident Detection Engine Started');
  }

  void pause() {
    if (!_isRunning || _isPaused) return;
    _isPaused = true;
    _sensorService.stopListening();
    _speedMonitor.stop();
    print('[Engine] Engine Paused');
  }

  void resume() {
    if (!_isRunning || !_isPaused) return;
    _isPaused = false;
    _sensorService.startListening();
    _speedMonitor.start();
    print('[Engine] Engine Resumed');
  }

  void _onEventDetected(EngineEventData eventData) {
    if (accidentDetected || _isPaused) return;

    final now = DateTime.now();

    switch (eventData.type) {
      case EngineEvent.impactDetected:
        _impactTime = now;
        _impactMagnitude = eventData.magnitude ?? 0.0;
        _inactivityDetector.startTracking();
        break;

      case EngineEvent.abnormalOrientationDetected:
        _orientationTime = now;
        _orientationMagnitude = eventData.magnitude ?? 0.0;
        break;

      case EngineEvent.inactivityDetected:
        _inactivityTime = now;
        break;

      case EngineEvent.inactivityWarning:
        break;

      case EngineEvent.accidentDetected:
        return;
    }

    _calculateConfidenceScore();
    _evaluateConditions();
  }

  void _calculateConfidenceScore() {
    final now = DateTime.now();
    confidenceScore = 0.0;

    if (_impactTime != null &&
        now.difference(_impactTime!) <= eventCorrelationWindow) {
      double magnitudeScale =
          (_impactMagnitude / (_motionAnalyzer.impactThreshold * 2))
              .clamp(0.5, 1.0);
      confidenceScore += 0.4 * magnitudeScale;
    }

    if (_orientationTime != null &&
        now.difference(_orientationTime!) <= eventCorrelationWindow) {
      double magnitudeScale = (_orientationMagnitude /
              (_orientationAnalyzer.rotationThreshold * 2))
          .clamp(0.5, 1.0);
      confidenceScore += 0.3 * magnitudeScale;
    }

    if (_inactivityTime != null &&
        now.difference(_inactivityTime!) <= eventCorrelationWindow) {
      confidenceScore += 0.3;
    }
  }

  void _evaluateConditions() {
    if (confidenceScore >= confidenceThreshold &&
        !accidentDetected &&
        !_mlValidationInProgress) {
      if (_mlValidator.isReady) {
        _mlValidationInProgress = true;
        final ruleConfidence = confidenceScore;
        _mlValidator.predict().then((mlScore) {
          _mlValidationInProgress = false;
          if (accidentDetected) return;

          if (mlScore >= 0.80) {
            accidentDetected = true;
            print('[Engine] ML confirmed crash (score: ${mlScore.toStringAsFixed(3)}, rule: ${(ruleConfidence * 100).toInt()}%)');
            _dispatcher.emit(EngineEvent.accidentDetected, magnitude: ruleConfidence);
          } else if (mlScore >= 0.50) {
            accidentDetected = true;
            print('[Engine] ML medium-confidence crash (score: ${mlScore.toStringAsFixed(3)})');
            _dispatcher.emit(EngineEvent.accidentDetected, magnitude: mlScore);
          } else {
            print('[Engine] ML rejected crash (score: ${mlScore.toStringAsFixed(3)}, rule: ${(ruleConfidence * 100).toInt()}%)');
            reset();
          }
        }).catchError((e) {
          _mlValidationInProgress = false;
          print('[Engine] ML prediction error: $e — falling back to rule-based');
          if (!accidentDetected) {
            accidentDetected = true;
            _dispatcher.emit(EngineEvent.accidentDetected, magnitude: ruleConfidence);
          }
        });
      } else {
        accidentDetected = true;
        print('[Engine] ACCIDENT DETECTED — ML not ready, using rule-based (Confidence: ${(confidenceScore * 100).toInt()}%)');
        _dispatcher.emit(EngineEvent.accidentDetected, magnitude: confidenceScore);
      }
    }
  }

  void reset() {
    accidentDetected = false;
    confidenceScore = 0.0;
    _impactTime = null;
    _orientationTime = null;
    _inactivityTime = null;
    _impactMagnitude = 0.0;
    _orientationMagnitude = 0.0;
    _mlValidationInProgress = false;

    _motionAnalyzer.reset();
    _orientationAnalyzer.reset();
    _inactivityDetector.reset();

    print('[Engine] Engine Reset');
  }

  void simulateEvent(EngineEvent type, {double? magnitude}) {
    if (type == EngineEvent.accidentDetected && magnitude != null) {
      confidenceScore = magnitude;
    }
    _dispatcher.emit(type, magnitude: magnitude);
  }

  /// Injects synthetic crash sensor data into the ML buffer and triggers
  /// rule-based evaluation so the full ML validation pipeline runs.
  /// Use this to verify ML is working on-device.
  void simulateCrashForMlValidation() {
    print('[Engine] Injecting synthetic crash data for ML validation...');
    _mlValidator.reset();

    // Phase 1: 20 samples of normal riding (low accel, mild gyro, 40 km/h)
    for (int i = 0; i < 20; i++) {
      _mlValidator.addReading(0.5, 0.3, 9.8, 0.1, 0.05, 0.02, 40.0);
    }
    // Phase 2: 10 samples of sudden high-G crash impact
    for (int i = 0; i < 10; i++) {
      _mlValidator.addReading(25.0, -18.0, 30.0, 8.0, -6.0, 7.5, 5.0);
    }
    // Phase 3: 20 samples of post-crash stillness (near-zero motion)
    for (int i = 0; i < 20; i++) {
      _mlValidator.addReading(0.1, 0.05, 0.2, 0.01, 0.0, 0.01, 0.0);
    }

    print('[Engine] ML buffer filled (${_mlValidator.isReady ? "ready" : "not ready"})');

    // Force rule-based confidence above threshold to trigger ML gate
    // Impact: 40.0 / (18*2=36) = 1.0 → 0.4 * 1.0 = 0.40
    // Orientation: 12.0 / (5*2=10) = 1.0 → 0.3 * 1.0 = 0.30
    // Total: 0.70 — meets the 0.7 threshold
    _impactTime = DateTime.now();
    _impactMagnitude = 40.0;
    _orientationTime = DateTime.now();
    _orientationMagnitude = 12.0;
    confidenceScore = 0.0;
    accidentDetected = false;
    _mlValidationInProgress = false;
    _calculateConfidenceScore();
    print('[Engine] Simulated rule confidence: ${(confidenceScore * 100).toInt()}%');
    _evaluateConditions();
  }

  void dispose() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _eventSub?.cancel();
    _sensorService.dispose();
    _speedMonitor.dispose();
    _mlValidator.dispose();
    _inactivityDetector.stopTracking();
    _isRunning = false;
    _isPaused = false;
    print('[Engine] Engine Disposed');
  }
}
