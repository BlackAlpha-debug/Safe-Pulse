import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/main.dart'; // import globalDetectionEngine and globalEmergencyService
import 'package:roadsos_app/accident_detection/events/event_dispatcher.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/emergency_handling/countdown_manager.dart';
import 'package:roadsos_app/services/plus_code_service.dart';
import 'package:roadsos_app/helper_network/location_index_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Subscription state handlers
  StreamSubscription<EmergencyState>? _emergencyStateSub;
  StreamSubscription<CountdownTick>? _countdownTickSub;
  StreamSubscription<EngineEventData>? _engineEventSub;
  StreamSubscription<Position>? _positionSub;

  // UI State
  EmergencyState _emergencyState = EmergencyState.idle;
  int _remainingSeconds = 10;
  double _countdownProgress = 0.0;
  double _confidenceScore = 0.0;
  EngineEventData? _latestEngineEvent;

  // GPS / Geolocation State
  LocationPermission _locationPermission = LocationPermission.denied;
  Position? _currentPosition;
  String _plusCode = 'Awaiting Location...';

  // Helper/Volunteer Presence State
  bool _helperModeActive = false;
  bool _updatingPresence = false;
  final double _helperReputation = 4.95;
  final int _helperActiveMissions = 0;

  // Ride Monitoring Simulation State
  Timer? _rideTimer;
  int _rideElapsedSeconds = 0;
  double _rideSimulatedSpeed = 0.0;
  double _rideSimulatedDistance = 0.0;

  @override
  void initState() {
    super.initState();
    _initSubscribers();
    _checkLocationPermissions();
  }

  @override
  void dispose() {
    _emergencyStateSub?.cancel();
    _countdownTickSub?.cancel();
    _engineEventSub?.cancel();
    _positionSub?.cancel();
    _rideTimer?.cancel();
    super.dispose();
  }

  void _initSubscribers() {
    // Listen to EmergencyState changes
    _emergencyStateSub = globalEmergencyService.stateStream.listen((state) {
      if (mounted) {
        setState(() {
          _emergencyState = state;
        });

        // Toggle ride simulation based on emergency state transitions
        if (state == EmergencyState.countdown || state == EmergencyState.alerting) {
          _stopRideSimulation();
        }
      }
    });

    // Listen to Emergency Countdown Ticks
    _countdownTickSub = globalEmergencyService.countdownTicks.listen((tick) {
      if (mounted) {
        setState(() {
          _remainingSeconds = tick.remaining;
          _countdownProgress = tick.progress;
        });
      }
    });

    // Listen to DetectionEngine events for reactive telemetry updates
    _engineEventSub = globalDetectionEngine.accidentEvents.listen((eventData) {
      if (mounted) {
        setState(() {
          _confidenceScore = globalDetectionEngine.confidenceScore;
          _latestEngineEvent = eventData;
        });

        if (eventData.type == EngineEvent.inactivityWarning) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.warning, color: RoadSoSColors.accentAmber),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Warning: High deceleration or anomaly detected. Calibrating baseline...',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
              backgroundColor: RoadSoSColors.amberDim,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    });
  }

  Future<void> _checkLocationPermissions() async {
    final permission = await Geolocator.checkPermission();
    if (mounted) {
      setState(() {
        _locationPermission = permission;
      });
      if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
        _startLocationUpdates();
      }
    }
  }

  Future<void> _requestLocationPermission() async {
    final permission = await Geolocator.requestPermission();
    if (mounted) {
      setState(() {
        _locationPermission = permission;
      });
      if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
        _startLocationUpdates();
      }
    }
  }

  void _startLocationUpdates() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen((position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _plusCode = PlusCodeService.encode(position.latitude, position.longitude);
        });

        if (_helperModeActive && !_updatingPresence) {
          _syncHelperPresence(position, 'ONLINE');
        }
      }
    }, onError: (e) {
      debugPrint('[GPS] Error retrieving position: $e');
    });
  }

  Future<void> _syncHelperPresence(Position pos, String status) async {
    if (_updatingPresence) return;
    setState(() {
      _updatingPresence = true;
    });

    final success = await LocationIndexService().updatePresence(
      'helper_dev_user', // dev profile UID
      pos.latitude,
      pos.longitude,
      status,
    );

    if (mounted) {
      setState(() {
        _updatingPresence = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success 
                ? 'Helper presence synced: status $status' 
                : 'Failed to update helper status on server.',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: success ? RoadSoSColors.accentTeal.withOpacity(0.8) : RoadSoSColors.accentRed,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Toggle sensor monitoring
  void _toggleMonitoring() {
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      // Pause
      globalDetectionEngine.pause();
      _stopRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring paused. Collision metrics dormant.'),
          backgroundColor: RoadSoSColors.bgElevated,
        ),
      );
    } else if (globalDetectionEngine.isPaused) {
      // Resume
      globalDetectionEngine.resume();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring resumed. Sensor analytics active.'),
          backgroundColor: RoadSoSColors.accentRed,
        ),
      );
    } else {
      // Start first time
      globalDetectionEngine.start();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring initialized. Crash Detection Engine ONLINE.'),
          backgroundColor: RoadSoSColors.accentRed,
        ),
      );
    }
    setState(() {});
  }

  // Ride simulation telemetry clock
  void _startRideSimulation() {
    _rideTimer?.cancel();
    _rideElapsedSeconds = 0;
    _rideSimulatedSpeed = 48.0;
    _rideSimulatedDistance = 0.0;

    _rideTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !globalDetectionEngine.isPaused) {
        setState(() {
          _rideElapsedSeconds++;
          // Random fluctuations to simulate realistic velocity metrics (decelerations/accelerations)
          final double drift = (DateTime.now().millisecond % 5) - 2.0; // -2 to +2
          _rideSimulatedSpeed = (_rideSimulatedSpeed + drift).clamp(35.0, 72.0);
          
          // distance = velocity (km/h) * time (s) / 3600 (seconds in hour)
          _rideSimulatedDistance += _rideSimulatedSpeed / 3600.0;
        });
      }
    });
  }

  void _stopRideSimulation() {
    _rideTimer?.cancel();
    _rideTimer = null;
    setState(() {
      _rideSimulatedSpeed = 0.0;
    });
  }

  String _formatElapsedTime(int totalSeconds) {
    final hours = (totalSeconds / 3600).floor();
    final minutes = ((totalSeconds % 3600) / 60).floor();
    final seconds = totalSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isEngineListening = globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;

    return Scaffold(
      body: Stack(
        children: [
          // Background Tech Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  RoadSoSColors.bgDeep,
                  Color(0xFF03070E),
                ],
              ),
            ),
          ),

          // Glowing background circles
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  if (isEngineListening)
                    BoxShadow(
                      color: RoadSoSColors.accentRed.withOpacity(0.06),
                      blurRadius: 100,
                      spreadRadius: 20,
                    ),
                ],
              ),
            ),
          ),

          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Floating glass style App Bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: RoadSoSColors.redDim,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: RoadSoSColors.accentRed.withOpacity(0.3)),
                              ),
                              child: const Icon(
                                Icons.emergency_rounded,
                                color: RoadSoSColors.accentRed,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ROAD.SOS',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                Text(
                                  'SYSTEMS OPERATIONAL',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: RoadSoSColors.accentTeal.withOpacity(0.9),
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        // Dashboard Mini Indicators
                        Row(
                          children: [
                            _buildMiniStatusPill(
                              label: 'GPS',
                              isActive: _currentPosition != null,
                              activeColor: RoadSoSColors.accentTeal,
                            ),
                            const SizedBox(width: 8),
                            _buildMiniStatusPill(
                              label: 'ENGINE',
                              isActive: isEngineListening,
                              activeColor: RoadSoSColors.accentRed,
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                ),

                // Pulsing Shield Radar Centerpiece
                SliverToBoxAdapter(
                  child: Container(
                    height: 260,
                    alignment: Alignment.center,
                    child: PulsingRadar(
                      isMonitoring: isEngineListening,
                      onTap: _toggleMonitoring,
                    ),
                  ),
                ),

                // Ride Monitoring Section (Tesla/Uber Driver style)
                if (isEngineListening)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ACTIVE TELEMETRY & TRIP MONITORING',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: RoadSoSColors.textSecondary,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GlassCard(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'SPEED',
                                      style: TextStyle(color: RoadSoSColors.textMuted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          _rideSimulatedSpeed.toStringAsFixed(0),
                                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
                                        ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          'km/h',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: RoadSoSColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Container(
                                  width: 1,
                                  height: 40,
                                  color: RoadSoSColors.border,
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'TRIP DISTANCE',
                                      style: TextStyle(color: RoadSoSColors.textMuted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          _rideSimulatedDistance.toStringAsFixed(2),
                                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
                                        ),
                                        const SizedBox(width: 4),
                                        const Text(
                                          'km',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: RoadSoSColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Container(
                                  width: 1,
                                  height: 40,
                                  color: RoadSoSColors.border,
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'ELAPSED TIME',
                                      style: TextStyle(color: RoadSoSColors.textMuted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _formatElapsedTime(_rideElapsedSeconds),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: RoadSoSColors.accentTeal,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),

                // 2x2 Translucent Glass Cards Grid
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.15,
                    ),
                    delegate: SliverChildListDelegate([
                      // Card 1: GPS Status
                      _buildGPSCard(),

                      // Card 2: Crash Engine Analytics
                      _buildEngineAnalyticsCard(),

                      // Card 3: Volunteer Presence Switch
                      _buildHelperNetworkCard(),

                      // Card 4: Emergency Contacts
                      _buildEmergencyContactsCard(),
                    ]),
                  ),
                ),

                // Bottom Demo Simulation Panel (Tesla style interface controls)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SIMULATION DECK & UTILITIES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: RoadSoSColors.textSecondary,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        GlassCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.terminal_rounded, size: 16, color: RoadSoSColors.accentAmber),
                                  SizedBox(width: 8),
                                  Text(
                                    'INCIDENT COMMAND SIMULATION',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: RoadSoSColors.accentAmber,
                                        side: const BorderSide(color: RoadSoSColors.accentAmber, width: 1.2),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: () {
                                        // Simulate minor deceleration event which triggers inactivity warnings
                                        globalDetectionEngine.simulateEvent(EngineEvent.inactivityWarning);
                                      },
                                      child: const Column(
                                        children: [
                                          Icon(Icons.warning_amber_rounded, size: 20),
                                          SizedBox(height: 4),
                                          Text(
                                            'MINOR WARNING',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: RoadSoSColors.accentRed,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: () {
                                        // Trigger a critical crash event - activates the Emergency state machine
                                        globalDetectionEngine.simulateEvent(
                                          EngineEvent.accidentDetected,
                                          magnitude: 0.94,
                                        );
                                      },
                                      child: const Column(
                                        children: [
                                          Icon(Icons.flash_on_rounded, size: 20),
                                          SizedBox(height: 4),
                                          Text(
                                            'CRITICAL CRASH',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: RoadSoSColors.textSecondary,
                                ),
                                onPressed: () {
                                  globalDetectionEngine.reset();
                                  setState(() {
                                    _confidenceScore = 0.0;
                                    _latestEngineEvent = null;
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Crash detection thresholds recalibrated to baseline.'),
                                      backgroundColor: RoadSoSColors.bgDeep,
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text(
                                  'RESET ENGINE STATE',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),

          // Fullscreen Glassmorphic Emergency State Overlay
          if (_emergencyState != EmergencyState.idle)
            EmergencyOverlay(
              state: _emergencyState,
              remainingSeconds: _remainingSeconds,
              progress: _countdownProgress,
              onCancel: () {
                globalEmergencyService.cancelEmergency();
              },
              onDismiss: () {
                // Programmatically force resetting the service back to idle
                globalDetectionEngine.reset();
                setState(() {
                  _emergencyState = EmergencyState.idle;
                  _confidenceScore = 0.0;
                  _latestEngineEvent = null;
                });
              },
            ),
        ],
      ),
    );
  }

  // --- WIDGET CONSTRUCTORS ---

  Widget _buildMiniStatusPill({
    required String label,
    required bool isActive,
    required Color activeColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? activeColor.withOpacity(0.12) : RoadSoSColors.bgElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive ? activeColor.withOpacity(0.3) : RoadSoSColors.border,
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? activeColor : RoadSoSColors.textMuted,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: isActive ? Colors.white : RoadSoSColors.textSecondary,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGPSCard() {
    final hasGPS = _currentPosition != null;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.gps_fixed_rounded, color: RoadSoSColors.accentTeal, size: 20),
              if (!hasGPS && _locationPermission == LocationPermission.denied)
                GestureDetector(
                  onTap: _requestLocationPermission,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: RoadSoSColors.accentRed.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'GRANT',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.accentRed),
                    ),
                  ),
                )
            ],
          ),
          const Spacer(),
          const Text(
            'GPS COORDINATES',
            style: TextStyle(fontSize: 10, color: RoadSoSColors.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          if (hasGPS) ...[
            Text(
              '${_currentPosition!.latitude.toStringAsFixed(4)}°, ${_currentPosition!.longitude.toStringAsFixed(4)}°',
              style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              'OLC: ${_plusCode.split('|').last.trim().replaceAll('📍 ', '')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ] else ...[
            const Text(
              'No Location Feed',
              style: TextStyle(fontSize: 13, color: RoadSoSColors.textSecondary, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              _locationPermission == LocationPermission.denied ? 'Tap to authorize GPS' : 'Acquiring satellite lock...',
              style: const TextStyle(fontSize: 10, color: RoadSoSColors.textMuted),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildEngineAnalyticsCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.analytics_rounded, color: RoadSoSColors.accentRed, size: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _confidenceScore > 0 ? RoadSoSColors.redDim : RoadSoSColors.tealDim,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _confidenceScore > 0 ? 'RISK' : 'NOMINAL',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: _confidenceScore > 0 ? RoadSoSColors.accentRed : RoadSoSColors.accentTeal,
                  ),
                ),
              )
            ],
          ),
          const Spacer(),
          const Text(
            'ENGINE CONFIDENCE',
            style: TextStyle(fontSize: 10, color: RoadSoSColors.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${(_confidenceScore * 100).toInt()}',
                style: const TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.w900),
              ),
              const SizedBox(width: 2),
              const Text(
                '%',
                style: TextStyle(fontSize: 12, color: RoadSoSColors.textSecondary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _latestEngineEvent != null 
                ? 'Last: ${_latestEngineEvent!.type.name.replaceAll('Detected', '').toUpperCase()}' 
                : 'Adaptive Threshold: 18g',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: RoadSoSColors.textSecondary),
          )
        ],
      ),
    );
  }

  Widget _buildHelperNetworkCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.volunteer_activism_rounded, color: RoadSoSColors.accentPurple, size: 20),
              SizedBox(
                height: 20,
                width: 38,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: Switch(
                    value: _helperModeActive,
                    activeColor: RoadSoSColors.accentPurple,
                    inactiveThumbColor: RoadSoSColors.textMuted,
                    inactiveTrackColor: RoadSoSColors.bgElevated,
                    onChanged: (val) {
                      if (_currentPosition == null && val) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cannot activate Helper Mode without GPS coordinates.'),
                            backgroundColor: RoadSoSColors.accentRed,
                          ),
                        );
                        return;
                      }

                      setState(() {
                        _helperModeActive = val;
                      });

                      if (val && _currentPosition != null) {
                        _syncHelperPresence(_currentPosition!, 'ONLINE');
                      } else {
                        // Notify server volunteer went offline
                        LocationIndexService().updatePresence(
                          'helper_dev_user',
                          _currentPosition?.latitude ?? 0.0,
                          _currentPosition?.longitude ?? 0.0,
                          'OFFLINE',
                        );
                      }
                    },
                  ),
                ),
              )
            ],
          ),
          const Spacer(),
          const Text(
            'VOLUNTEER NETWORK',
            style: TextStyle(fontSize: 10, color: RoadSoSColors.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Text(
            _helperModeActive ? 'MODE: ONLINE' : 'MODE: INACTIVE',
            style: TextStyle(
              fontSize: 12,
              color: _helperModeActive ? RoadSoSColors.accentPurple : RoadSoSColors.textSecondary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(Icons.star, color: RoadSoSColors.accentAmber, size: 10),
              const SizedBox(width: 4),
              Text(
                '$_helperReputation Rating  |  $_helperActiveMissions Active',
                style: const TextStyle(fontSize: 9, color: RoadSoSColors.textSecondary),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildEmergencyContactsCard() {
    final count = globalEmergencyService.emergencyContacts.length;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(Icons.contact_phone_rounded, color: RoadSoSColors.accentAmber, size: 20),
            ],
          ),
          const Spacer(),
          const Text(
            'EMERGENCY CONTACTS',
            style: TextStyle(fontSize: 10, color: RoadSoSColors.textMuted, fontWeight: FontWeight.w800, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$count',
                style: const TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.w900),
              ),
              const SizedBox(width: 4),
              const Text(
                'numbers registered',
                style: TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Broadcasting failsafe SMS & locations',
            style: TextStyle(fontSize: 8, color: RoadSoSColors.textMuted),
          )
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  PULSING RADAR STATEFUL WIDGET
// ─────────────────────────────────────────────

class PulsingRadar extends StatefulWidget {
  final bool isMonitoring;
  final VoidCallback onTap;

  const PulsingRadar({
    super.key,
    required this.isMonitoring,
    required this.onTap,
  });

  @override
  State<PulsingRadar> createState() => _PulsingRadarState();
}

class _PulsingRadarState extends State<PulsingRadar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    if (widget.isMonitoring) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PulsingRadar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isMonitoring && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isMonitoring && _controller.isAnimating) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.isMonitoring)
            ...List.generate(3, (index) {
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final progress = (_controller.value + (index / 3.0)) % 1.0;
                  return Container(
                    width: 130 + (progress * 110),
                    height: 130 + (progress * 110),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: RoadSoSColors.accentRed.withOpacity((1.0 - progress) * 0.45),
                        width: 2.0,
                      ),
                    ),
                  );
                },
              );
            }),
          
          // Outer Glow
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
              boxShadow: [
                BoxShadow(
                  color: widget.isMonitoring 
                      ? RoadSoSColors.accentRed.withOpacity(0.18)
                      : Colors.transparent,
                  blurRadius: 30,
                  spreadRadius: 5,
                )
              ]
            ),
          ),

          // Central Command Shield Button
          Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: widget.isMonitoring 
                    ? [
                        RoadSoSColors.accentRed,
                        RoadSoSColors.redDim,
                      ]
                    : [
                        RoadSoSColors.bgElevated,
                        RoadSoSColors.bgDeep,
                      ],
              ),
              border: Border.all(
                color: widget.isMonitoring ? Colors.white70 : RoadSoSColors.border,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.isMonitoring ? Icons.shield_rounded : Icons.shield_outlined,
                  size: 38,
                  color: widget.isMonitoring ? Colors.white : RoadSoSColors.textSecondary,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.isMonitoring ? 'MONITOR' : 'ENGINE',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  widget.isMonitoring ? 'ON' : 'OFF',
                  style: TextStyle(
                    color: widget.isMonitoring ? RoadSoSColors.accentTeal : RoadSoSColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  GLASS CARD CUSTOM DECORATOR
// ─────────────────────────────────────────────

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double blur;
  final double borderRadius;
  final Color borderColor;
  final Color fillColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.blur = 16.0,
    this.borderRadius = 16.0,
    this.borderColor = const Color(0x1B2A4070),
    this.fillColor = const Color(0x120C1524),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  EMERGENCY FULLSCREEN OVERLAY
// ─────────────────────────────────────────────

class EmergencyOverlay extends StatelessWidget {
  final EmergencyState state;
  final int remainingSeconds;
  final double progress;
  final VoidCallback onCancel;
  final VoidCallback onDismiss;

  const EmergencyOverlay({
    super.key,
    required this.state,
    required this.remainingSeconds,
    required this.progress,
    required this.onCancel,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    Color overlayColor = const Color(0xEC340A0A); // deep emergency red
    if (state == EmergencyState.alerting) {
      overlayColor = const Color(0xEC1D0E29); // command alert purple
    } else if (state == EmergencyState.completed) {
      overlayColor = const Color(0xEC072018); // incident secure teal
    } else if (state == EmergencyState.cancelled) {
      overlayColor = const Color(0xEC151515); // cancelled dark grey
    }

    return Positioned.fill(
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
          child: Container(
            color: overlayColor,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildHeader(),
                    const Spacer(),
                    _buildBody(),
                    const Spacer(),
                    _buildFooter(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    IconData icon;
    Color color;
    String title;
    String subtitle;

    switch (state) {
      case EmergencyState.countdown:
        icon = Icons.warning_amber_rounded;
        color = RoadSoSColors.accentRed;
        title = 'CRASH DETECTED';
        subtitle = 'Analyzing deceleration and impact metrics...';
        break;
      case EmergencyState.alerting:
        icon = Icons.radar_rounded;
        color = RoadSoSColors.accentPurple;
        title = 'SOS BROADCASTING';
        subtitle = 'Transmitting data payload to satellite/helper cells...';
        break;
      case EmergencyState.completed:
        icon = Icons.verified_user_rounded;
        color = RoadSoSColors.accentTeal;
        title = 'INCIDENT ESTABLISHED';
        subtitle = 'Help response activated. Search rings initiated.';
        break;
      case EmergencyState.cancelled:
        icon = Icons.cancel_outlined;
        color = RoadSoSColors.textSecondary;
        title = 'ALERT DE-ESCALATED';
        subtitle = 'Emergency trigger aborted by device owner.';
        break;
      default:
        icon = Icons.info_outline;
        color = Colors.white;
        title = 'SYSTEM STATE';
        subtitle = '';
    }

    return Column(
      children: [
        Icon(icon, size: 76, color: color),
        const SizedBox(height: 18),
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 2.0,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (state == EmergencyState.countdown) {
      return Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 170,
            height: 170,
            child: CircularProgressIndicator(
              value: 1.0 - progress,
              strokeWidth: 8,
              valueColor: const AlwaysStoppedAnimation<Color>(RoadSoSColors.accentRed),
              backgroundColor: Colors.white12,
            ),
          ),
          Text(
            '$remainingSeconds',
            style: const TextStyle(
              fontSize: 64,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      );
    } else if (state == EmergencyState.alerting) {
      return const Column(
        children: [
          SizedBox(
            width: 70,
            height: 70,
            child: CircularProgressIndicator(
              strokeWidth: 5,
              valueColor: AlwaysStoppedAnimation<Color>(RoadSoSColors.accentPurple),
            ),
          ),
          SizedBox(height: 24),
          Text(
            'Sending fail-safe SMS and indexing Firestore...',
            style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
          )
        ],
      );
    } else if (state == EmergencyState.completed) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on, color: RoadSoSColors.accentTeal, size: 20),
                SizedBox(width: 8),
                Text(
                  'Continuous GPS Tracking Active',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'FCM Search Rings are active.\nLocal helper nodes have been alerted.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          )
        ],
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Widget _buildFooter() {
    if (state == EmergencyState.countdown) {
      return Column(
        children: [
          const Text(
            'To dismiss this emergency state, hold or tap cancel below.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white60,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF340A0A),
              padding: const EdgeInsets.symmetric(horizontal: 42, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: 4,
            ),
            onPressed: onCancel,
            child: const Text(
              'CANCEL EMERGENCY',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ],
      );
    } else if (state == EmergencyState.completed || state == EmergencyState.cancelled) {
      return ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white12,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
            side: const BorderSide(color: Colors.white24),
          ),
        ),
        onPressed: onDismiss,
        child: const Text(
          'DISMISS COMMAND SHELL',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }
}
