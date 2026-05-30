import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/main.dart'; // import globalDetectionEngine and globalEmergencyService
import 'package:roadsos_app/accident_detection/events/event_dispatcher.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/emergency_handling/countdown_manager.dart';
import 'package:roadsos_app/services/plus_code_service.dart';
import 'package:roadsos_app/helper_network/location_index_service.dart';
import 'package:roadsos_app/features/helper/helper_response_screen.dart';
import 'package:roadsos_app/ui/screens/medical_id_screen.dart';
import 'package:roadsos_app/ui/screens/simulated_lock_screen.dart';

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

  // UI Navigation State
  int _selectedTabIndex = 0;
  int _logoTapCount = 0;
  bool _showDemoDeck = false;

  // Emergency State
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
  bool _showSimulatedIncidentRequest = false;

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
                  const Icon(Icons.warning, color: RoadSoSColors.warning),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Warning: High deceleration or anomaly detected. Calibrating baseline...',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
          backgroundColor: success ? RoadSoSColors.rescueTeal.withOpacity(0.8) : RoadSoSColors.critical,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _toggleMonitoring() {
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      globalDetectionEngine.pause();
      _stopRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring paused. Collision metrics dormant.'),
          backgroundColor: RoadSoSColors.bgElevatedDark,
        ),
      );
    } else if (globalDetectionEngine.isPaused) {
      globalDetectionEngine.resume();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring resumed. Sensor analytics active.'),
          backgroundColor: RoadSoSColors.critical,
        ),
      );
    } else {
      globalDetectionEngine.start();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring initialized. Crash Detection Engine ONLINE.'),
          backgroundColor: RoadSoSColors.critical,
        ),
      );
    }
    setState(() {});
  }

  void _startRideSimulation() {
    _rideTimer?.cancel();
    _rideElapsedSeconds = 0;
    _rideSimulatedSpeed = 48.0;
    _rideSimulatedDistance = 0.0;

    _rideTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !globalDetectionEngine.isPaused) {
        setState(() {
          _rideElapsedSeconds++;
          final double drift = (DateTime.now().millisecond % 5) - 2.0;
          _rideSimulatedSpeed = (_rideSimulatedSpeed + drift).clamp(35.0, 72.0);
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

  void _onLogoTapped() {
    setState(() {
      _logoTapCount++;
      if (_logoTapCount >= 5) {
        _showDemoDeck = !_showDemoDeck;
        _logoTapCount = 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _showDemoDeck 
                  ? 'Demo Command Deck activated (Swipe up from bottom)' 
                  : 'Demo Command Deck deactivated',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: RoadSoSColors.warning,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEngineListening = globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;

    return Scaffold(
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedTabIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.directions_bike_rounded),
            selectedIcon: Icon(Icons.directions_bike_rounded, color: RoadSoSColors.critical),
            label: 'Rider Mode',
          ),
          NavigationDestination(
            icon: Icon(Icons.volunteer_activism_rounded),
            selectedIcon: Icon(Icons.volunteer_activism_rounded, color: RoadSoSColors.volunteerPurple),
            label: 'Volunteer Shield',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background Gradient Canvas
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [RoadSoSColors.bgDeepDark, const Color(0xFF03070E)]
                    : [RoadSoSColors.bgDeepLight, const Color(0xFFE2E7F0)],
              ),
            ),
          ),

          // Glowing dynamic ambiance dots (Dark mode only for visual wow)
          if (Theme.of(context).brightness == Brightness.dark)
            Positioned(
              top: -60,
              right: -60,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _selectedTabIndex == 0
                          ? (isEngineListening 
                              ? RoadSoSColors.critical.withOpacity(0.08) 
                              : RoadSoSColors.success.withOpacity(0.04))
                          : RoadSoSColors.volunteerPurple.withOpacity(0.06),
                      blurRadius: 90,
                      spreadRadius: 20,
                    ),
                  ],
                ),
              ),
            ),

          SafeArea(
            child: Column(
              children: [
                // Top Custom Header App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: _onLogoTapped,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _selectedTabIndex == 0 ? RoadSoSColors.redDim : RoadSoSColors.purpleDim,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _selectedTabIndex == 0 ? Icons.emergency_rounded : Icons.shield_rounded,
                                color: _selectedTabIndex == 0 ? RoadSoSColors.critical : RoadSoSColors.volunteerPurple,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ROAD.SOS',
                                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                Text(
                                  _selectedTabIndex == 0 ? 'ACTIVE RIDER SHIELD' : 'COMMUNITY VOLUNTEER SHIELD',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                    color: _selectedTabIndex == 0 ? RoadSoSColors.rescueTeal : RoadSoSColors.volunteerPurple,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Mini Network indicator + Lock bypass
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.lock_outline_rounded, size: 16),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const SimulatedLockScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: RoadSoSColors.rescueTeal,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'OS-OK',
                                  style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold),
                                )
                              ],
                            ),
                          )
                        ],
                      )
                    ],
                  ),
                ),

                // Tab Contents
                Expanded(
                  child: IndexedStack(
                    index: _selectedTabIndex,
                    children: [
                      _buildRiderTab(isEngineListening),
                      _buildVolunteerTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Hidden Demo simulation Drawer
          if (_showDemoDeck)
            _buildDemoDeckDrawer(isEngineListening),

          // Fullscreen Premium Accident Detected Overlay
          if (_emergencyState != EmergencyState.idle)
            _buildAccidentAlertOverlay(),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  RIDER TAB (ACTIVE MONITORING VIEW)
  // ─────────────────────────────────────────────

  Widget _buildRiderTab(bool isEngineListening) {
    final count = globalEmergencyService.emergencyContacts.length;
    final hasGPS = _currentPosition != null;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          // Tagline/Above the fold banner
          Text(
            'Help reaches people even when they cannot ask for it.',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 16),

          // Big System Status Card
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SYSTEM STATUS',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isEngineListening ? 'Monitoring Active' : 'System Dormant',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: isEngineListening ? RoadSoSColors.rescueTeal : Colors.white60,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isEngineListening ? RoadSoSColors.rescueTeal : Colors.white24,
                        boxShadow: [
                          if (isEngineListening)
                            BoxShadow(
                              color: RoadSoSColors.rescueTeal.withOpacity(0.5),
                              blurRadius: 6,
                              spreadRadius: 2,
                            )
                        ],
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.radar_rounded,
                          size: 16,
                          color: isEngineListening ? RoadSoSColors.critical : Colors.white30,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isEngineListening ? 'G-Baseline Calibrated' : 'Engine Inactive',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.contact_phone_rounded,
                          size: 16,
                          color: count > 0 ? RoadSoSColors.warning : Colors.white30,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$count Contacts Verified',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
                if (isEngineListening) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Active Ride: ${_formatElapsedTime(_rideElapsedSeconds)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: RoadSoSColors.rescueTeal,
                          fontFamily: 'monospace',
                        ),
                      ),
                      Text(
                        'Simulated Distance: ${_rideSimulatedDistance.toStringAsFixed(2)} km',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: RoadSoSColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Action CTA
          SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isEngineListening ? RoadSoSColors.critical : RoadSoSColors.rescueTeal,
                foregroundColor: Colors.white,
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: Icon(isEngineListening ? Icons.pause_circle_filled_rounded : Icons.play_arrow_rounded),
              label: Text(
                isEngineListening ? 'PAUSE MONITORING' : 'START RIDE MONITORING',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5),
              ),
              onPressed: _toggleMonitoring,
            ),
          ),
          const SizedBox(height: 24),

          // Live Telemetry Cards Grid
          const Text(
            'LIVE TRIP TELEMETRY',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.2,
            children: [
              // Speed Card
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.speed_rounded, color: RoadSoSColors.rescueTeal, size: 20),
                    const Spacer(),
                    const Text('CURRENT SPEED', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: RoadSoSColors.textMuted)),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _rideSimulatedSpeed.toStringAsFixed(0),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 4),
                        const Text('km/h', style: TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary)),
                      ],
                    ),
                  ],
                ),
              ),
              // GPS Card
              GestureDetector(
                onTap: hasGPS ? null : _requestLocationPermission,
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.satellite_alt_rounded, color: RoadSoSColors.success, size: 20),
                      const Spacer(),
                    const Text('GPS ACCURACY', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: RoadSoSColors.textMuted)),
                    const SizedBox(height: 4),
                    Text(
                      hasGPS ? 'Lock: High' : 'Searching Satellites...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13, 
                        fontWeight: FontWeight.w900,
                        color: hasGPS ? Colors.white : RoadSoSColors.warning,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasGPS ? _plusCode.split('|').last.trim().replaceAll('📍 ', '') : 'Awaiting sync',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 8, color: RoadSoSColors.textSecondary),
                    ),
                  ],
                ),
              ),
              ),
              // Confidence Card
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.analytics_rounded, color: RoadSoSColors.critical, size: 20),
                    const Spacer(),
                    const Text('ENGINE CONFIDENCE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: RoadSoSColors.textMuted)),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${(_confidenceScore * 100).toInt()}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 2),
                        const Text('%', style: TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _latestEngineEvent != null 
                          ? 'LAST: ${_latestEngineEvent!.type.name.toUpperCase()}' 
                          : 'Baseline: Stable',
                      style: const TextStyle(fontSize: 8, color: RoadSoSColors.textSecondary),
                    ),
                  ],
                ),
              ),
              // Battery/Diagnostic Card
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.battery_charging_full_rounded, color: RoadSoSColors.warning, size: 20),
                    const Spacer(),
                    const Text('BATTERY SAVER', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: RoadSoSColors.textMuted)),
                    const SizedBox(height: 4),
                    const Text(
                      '87% (Optimized)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Background process safe',
                      style: TextStyle(fontSize: 8, color: RoadSoSColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Emergency Readiness Summary
          const Text(
            'EMERGENCY READINESS SHIELD',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: RoadSoSColors.redDim,
                    child: Icon(Icons.contact_phone_rounded, color: RoadSoSColors.critical, size: 18),
                  ),
                  title: const Text('Emergency Contacts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: const Text('Twilio SMS auto-broadcast verified', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: RoadSoSColors.tealDim,
                    child: Icon(Icons.location_on_rounded, color: RoadSoSColors.rescueTeal, size: 18),
                  ),
                  title: const Text('Volunteer Networks', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: const Text('9-Grid Geohash proximity active', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: RoadSoSColors.redDim,
                    child: Icon(Icons.medical_services_rounded, color: RoadSoSColors.critical, size: 18),
                  ),
                  title: const Text('Emergency Medical ID Card', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: const Text('Responders can access health stats instantly', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MedicalIDScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  VOLUNTEER TAB (UBER DRIVER EXPERIENCE)
  // ─────────────────────────────────────────────

  Widget _buildVolunteerTab() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),
          // Header / Availability Toggle Banner
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _helperModeActive ? RoadSoSColors.volunteerPurple : Colors.white24,
                        boxShadow: [
                          if (_helperModeActive)
                            BoxShadow(
                              color: RoadSoSColors.volunteerPurple.withOpacity(0.5),
                              blurRadius: 6,
                              spreadRadius: 2,
                            )
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _helperModeActive ? 'DUTY: AVAILABLE' : 'DUTY: OFFLINE',
                          style: TextStyle(
                            fontSize: 13, 
                            fontWeight: FontWeight.w900, 
                            color: _helperModeActive ? RoadSoSColors.volunteerPurple : Colors.white60,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _helperModeActive 
                              ? 'Active Proximity Scan Running ($_helperActiveMissions Missions)' 
                              : 'Ready to assist nearby incidents',
                          style: const TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                Switch(
                  value: _helperModeActive,
                  activeColor: RoadSoSColors.volunteerPurple,
                  onChanged: (val) {
                    if (_currentPosition == null && val) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cannot activate Helper Mode without GPS coordinates.'),
                          backgroundColor: RoadSoSColors.critical,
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
                      LocationIndexService().updatePresence(
                        'helper_dev_user',
                        _currentPosition?.latitude ?? 0.0,
                        _currentPosition?.longitude ?? 0.0,
                        'OFFLINE',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Statistics Grid (Lives Assisted, Proximity Rating, Average Response Time)
          const Text(
            'VOLUNTEER RESPONSE HISTORY',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      const Text('ASSISTS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMuted)),
                      const SizedBox(height: 6),
                      Text('8', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: RoadSoSColors.volunteerPurple)),
                      const SizedBox(height: 4),
                      const Text('Lives Saved', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      const Text('RATING', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMuted)),
                      const SizedBox(height: 6),
                      Text('$_helperReputation', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: RoadSoSColors.warning)),
                      const SizedBox(height: 4),
                      const Text('Reputation', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      const Text('RESP. TIME', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMuted)),
                      const SizedBox(height: 6),
                      Text('3.4m', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: RoadSoSColors.rescueTeal)),
                      const SizedBox(height: 4),
                      const Text('Average', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Active Scan Status Map / Geohash Node List
          const Text(
            'NEARBY ACTIVE EMERGENCY RADAR',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),

          if (_showSimulatedIncidentRequest) ...[
            // Simulated Active Request Card (Uber Driver style incoming prompt)
            Card(
              color: RoadSoSColors.critical.withOpacity(0.12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: RoadSoSColors.critical, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.emergency_rounded, color: RoadSoSColors.critical, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'ACCIDENT NEARBY',
                              style: TextStyle(color: RoadSoSColors.critical, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                            ),
                          ],
                        ),
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: RoadSoSColors.critical,
                          child: Text(
                            '!',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        )
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Deceleration Crash Anomaly Detected',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Distance: ~120m away', style: TextStyle(fontSize: 12, color: Colors.white70)),
                        Text('Severity: CRITICAL', style: TextStyle(fontSize: 12, color: RoadSoSColors.critical, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white60,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              setState(() {
                                _showSimulatedIncidentRequest = false;
                              });
                            },
                            child: const Text('DECLINE', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: RoadSoSColors.critical,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              setState(() {
                                _showSimulatedIncidentRequest = false;
                              });
                              // Open the Response Screen
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const HelperResponseScreen(
                                    incidentId: 'simulated_crash_incident',
                                    helperUid: 'helper_dev_user',
                                    distanceMeters: 120.0,
                                    city: 'IIT Madras',
                                  ),
                                ),
                              );
                            },
                            child: const Text('RESPOND', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ),
          ] else ...[
            // Default Radar Idle view
            GlassCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _helperModeActive 
                                ? RoadSoSColors.volunteerPurple.withOpacity(0.08) 
                                : Colors.white.withOpacity(0.04),
                          ),
                          child: Icon(
                            Icons.wifi_tethering_rounded, 
                            size: 32, 
                            color: _helperModeActive ? RoadSoSColors.volunteerPurple : Colors.white30,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _helperModeActive ? 'Active Proximity Scan Running' : 'Duty Mode Offline',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _helperModeActive 
                              ? 'Scanning for local crash coordinate broadcasts...' 
                              : 'Go online to start scanning your local area.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  SECRET FLOATING SIMULATOR COMMAND DECK
  // ─────────────────────────────────────────────

  Widget _buildDemoDeckDrawer(bool isEngineListening) {
    return Positioned(
      bottom: 20,
      left: 16,
      right: 16,
      child: GlassCard(
        borderColor: RoadSoSColors.warning.withOpacity(0.4),
        fillColor: const Color(0xF2070D18), // deep translucent overlay
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.terminal_rounded, size: 16, color: RoadSoSColors.warning),
                    SizedBox(width: 8),
                    Text(
                      'SIMULATION COMMAND CONSOLE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.white54),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    setState(() {
                      _showDemoDeck = false;
                    });
                  },
                )
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RoadSoSColors.warning,
                      side: const BorderSide(color: RoadSoSColors.warning, width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      globalDetectionEngine.simulateEvent(EngineEvent.inactivityWarning);
                    },
                    child: const Text('MINOR INCIDENT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RoadSoSColors.critical,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      // Trigger simulated incident request for volunteer
                      setState(() {
                        _showSimulatedIncidentRequest = true;
                      });

                      // Trigger actual crash event overlay
                      globalDetectionEngine.simulateEvent(
                        EngineEvent.accidentDetected,
                        magnitude: 0.94,
                      );
                    },
                    child: const Text('CRITICAL CRASH', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: RoadSoSColors.textSecondary),
              onPressed: () {
                globalDetectionEngine.reset();
                setState(() {
                  _confidenceScore = 0.0;
                  _latestEngineEvent = null;
                  _showSimulatedIncidentRequest = false;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Crash detection telemetry reset to baseline.')),
                );
              },
              icon: const Icon(Icons.refresh_rounded, size: 14),
              label: const Text('RESET SIMULATOR STATE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  REASSURING ACCIDENT DETECTED OVERLAY
  // ─────────────────────────────────────────────

  Widget _buildAccidentAlertOverlay() {
    Color overlayColor = const Color(0xF21C0606); // deep reassuring dark-red
    String subtitle = 'Impact telemetry suggests a potential incident.';
    IconData headerIcon = Icons.emergency_rounded;
    Color alertColor = RoadSoSColors.critical;

    if (_emergencyState == EmergencyState.alerting) {
      overlayColor = const Color(0xF211071B); // deep purple alerting
      subtitle = 'Transmitting data payload to emergency responders...';
      headerIcon = Icons.wifi_tethering_rounded;
      alertColor = RoadSoSColors.volunteerPurple;
    } else if (_emergencyState == EmergencyState.completed) {
      overlayColor = const Color(0xF2031B15); // deep teal completed
      subtitle = 'Alert dispatched successfully. Helpers notified.';
      headerIcon = Icons.verified_user_rounded;
      alertColor = RoadSoSColors.rescueTeal;
    } else if (_emergencyState == EmergencyState.cancelled) {
      overlayColor = const Color(0xF2121212); // dark grey cancelled
      subtitle = 'Incident de-escalated. No emergency alerts sent.';
      headerIcon = Icons.cancel_outlined;
      alertColor = RoadSoSColors.textSecondary;
    }

    return Positioned.fill(
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0),
          child: Container(
            color: overlayColor,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Top Header / Medical ID Shortcut
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(width: 48), // spacer balance
                        Icon(headerIcon, size: 58, color: alertColor),
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.08),
                            padding: const EdgeInsets.all(12),
                          ),
                          icon: const Icon(Icons.medical_services_rounded, color: RoadSoSColors.critical),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const MedicalIDScreen(isReadOnly: true),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _emergencyState == EmergencyState.countdown ? 'ACCIDENT DETECTED' : _emergencyState.name.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: Colors.white70),
                    ),
                    const Spacer(),

                    // Body Visual (Countdown Ring or Toggles)
                    if (_emergencyState == EmergencyState.countdown) ...[
                      CountdownRing(
                        remainingSeconds: _remainingSeconds,
                        progress: _countdownProgress,
                        color: alertColor,
                      ),
                      const SizedBox(height: 28),
                      // Actions checklist (Shows reassurance/steps taken)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          children: [
                            const ChecklistTile(label: 'GPS Location Lock Verified', isCompleted: true),
                            ChecklistTile(label: 'Failsafe SMS Queue Ready', isCompleted: _remainingSeconds <= 8),
                            ChecklistTile(label: 'Helper Network Search Triggered', isCompleted: _remainingSeconds <= 5),
                          ],
                        ),
                      ),
                    ] else if (_emergencyState == EmergencyState.alerting) ...[
                      const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(RoadSoSColors.volunteerPurple)),
                      const SizedBox(height: 20),
                      const Text(
                        'Voice Warning Active: "Help is being notified"',
                        style: TextStyle(color: Colors.white70, fontStyle: FontStyle.italic),
                      ),
                    ] else if (_emergencyState == EmergencyState.completed) ...[
                      const Icon(Icons.check_circle_rounded, size: 84, color: RoadSoSColors.rescueTeal),
                      const SizedBox(height: 16),
                      const Text(
                        'Live tracking URL link is active.\nRegistered emergency contacts notified.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                      ),
                    ] else ...[
                      const Icon(Icons.info_outline, size: 84, color: Colors.white24),
                    ],

                    const Spacer(),

                    // Footer Buttons
                    if (_emergencyState == EmergencyState.countdown) ...[
                      const Text(
                        'If you are uninjured, please swipe the slider below to cancel the automated response.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.3),
                      ),
                      const SizedBox(height: 18),
                      SwipeToConfirmButton(
                        text: 'SWIPE: I AM SAFE',
                        thumbColor: Colors.white,
                        trackColor: Colors.white.withOpacity(0.08),
                        onConfirm: () {
                          globalEmergencyService.cancelEmergency();
                        },
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () {
                          globalEmergencyService.cancelEmergency();
                        },
                        child: const Text(
                          'Tap to Abort Alert',
                          style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold),
                        ),
                      )
                    ] else ...[
                      // Dismiss state
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white12,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(color: Colors.white24),
                            ),
                          ),
                          onPressed: () {
                            globalDetectionEngine.reset();
                            setState(() {
                              _emergencyState = EmergencyState.idle;
                              _confidenceScore = 0.0;
                              _latestEngineEvent = null;
                            });
                          },
                          child: const Text('DISMISS MONITORING SHELL', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ]
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
