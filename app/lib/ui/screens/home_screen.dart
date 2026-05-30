import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/main.dart'; // globalDetectionEngine and globalEmergencyService
import 'package:roadsos_app/accident_detection/events/event_dispatcher.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/emergency_handling/countdown_manager.dart';
import 'package:roadsos_app/services/plus_code_service.dart';
import 'package:roadsos_app/helper_network/location_index_service.dart';
import 'package:roadsos_app/features/helper/helper_response_screen.dart';
import 'package:roadsos_app/ui/screens/medical_id_screen.dart';
import 'package:roadsos_app/ui/screens/simulated_lock_screen.dart';
import 'package:roadsos_app/services/socket_service.dart';

enum UserRole { rider, volunteer, dispatcher }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Active Role State
  UserRole _currentRole = UserRole.rider;

  // Subscription state handlers
  StreamSubscription<EmergencyState>? _emergencyStateSub;
  StreamSubscription<CountdownTick>? _countdownTickSub;
  StreamSubscription<EngineEventData>? _engineEventSub;
  StreamSubscription<Position>? _positionSub;

  // Navigation state (separate index per role to avoid boundary issues)
  int _riderTabIndex = 0;
  int _volunteerTabIndex = 0;
  int _dispatcherTabIndex = 0;

  // Version/Backdoor developer state
  int _logoTapCount = 0;
  bool _showDemoDeck = false;

  // Emergency State (Rider)
  EmergencyState _emergencyState = EmergencyState.idle;
  int _remainingSeconds = 10;
  double _countdownProgress = 0.0;
  double _confidenceScore = 0.0;
  EngineEventData? _latestEngineEvent;

  // GPS State
  LocationPermission _locationPermission = LocationPermission.denied;
  Position? _currentPosition;
  String _plusCode = 'Awaiting Location...';

  // Volunteer State
  bool _helperModeActive = false;
  bool _updatingPresence = false;
  final double _helperReputation = 4.95;
  final int _helperAssistsCount = 8;
  bool _showSimulatedIncidentRequest = false;

  // Volunteer Mission state
  bool _activeVolunteerMission = false;
  String _activeMissionStatus = 'ASSIGNED'; // ASSIGNED, EN_ROUTE, ON_SCENE, COMPLETED

  // Dispatcher State
  List<Map<String, dynamic>> _dispatcherIncidents = [];
  List<Map<String, dynamic>> _dispatcherVolunteers = [];

  // Ride Simulation Telemetry
  Timer? _rideTimer;
  int _rideElapsedSeconds = 0;
  double _rideSimulatedSpeed = 0.0;
  double _rideSimulatedDistance = 0.0;

  @override
  void initState() {
    super.initState();
    _initSubscribers();
    _checkLocationPermissions();
    _initDispatcherMockData();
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

  void _initDispatcherMockData() {
    _dispatcherIncidents = [
      {
        'id': 'incident_101',
        'location': 'NH48, Koyambedu, Chennai',
        'coords': '13.0722° N, 80.1901° E',
        'confidence': 0.94,
        'severity': 'CRITICAL',
        'status': 'ACTIVE',
        'dispatched': <String>[],
      },
      {
        'id': 'incident_102',
        'location': 'IIT Madras, Adyar',
        'coords': '12.9915° N, 80.2337° E',
        'confidence': 0.81,
        'severity': 'HIGH',
        'status': 'ACTIVE',
        'dispatched': <String>[],
      }
    ];

    _dispatcherVolunteers = [
      {
        'id': 'helper_101',
        'name': 'Arjun Kumar',
        'phone': '+919876543210',
        'status': 'ONLINE',
        'distance': '450m away',
      },
      {
        'id': 'helper_102',
        'name': 'Siddharth R',
        'phone': '+918765432109',
        'status': 'ONLINE',
        'distance': '1.2km away',
      }
    ];
  }

  void _initSubscribers() {
    _emergencyStateSub = globalEmergencyService.stateStream.listen((state) {
      if (mounted) {
        setState(() {
          _emergencyState = state;
        });
        if (state == EmergencyState.countdown || state == EmergencyState.alerting) {
          _stopRideSimulation();
        }
      }
    });

    _countdownTickSub = globalEmergencyService.countdownTicks.listen((tick) {
      if (mounted) {
        setState(() {
          _remainingSeconds = tick.remaining;
          _countdownProgress = tick.progress;
        });
      }
    });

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
                  const Icon(Icons.warning_amber_rounded, color: RoadSoSColors.warning),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Warning: Deceleration anomaly. Adjusting calibration...',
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
      debugPrint('[GPS] Location tracking error: $e');
    });
  }

  Future<void> _syncHelperPresence(Position pos, String status) async {
    if (_updatingPresence) return;
    setState(() {
      _updatingPresence = true;
    });

    final success = await LocationIndexService().updatePresence(
      'helper_dev_user',
      pos.latitude,
      pos.longitude,
      status,
    );

    if (mounted) {
      setState(() {
        _updatingPresence = false;
      });
    }
  }

  void _toggleMonitoring() {
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      globalDetectionEngine.pause();
      _stopRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring paused. Collision sensors dormant.'),
          backgroundColor: RoadSoSColors.bgElevatedDark,
        ),
      );
    } else if (globalDetectionEngine.isPaused) {
      globalDetectionEngine.resume();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring active. Telemetry stream analytical.'),
          backgroundColor: RoadSoSColors.critical,
        ),
      );
    } else {
      globalDetectionEngine.start();
      _startRideSimulation();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Monitoring initialized. Autonomous collision engine active.'),
          backgroundColor: RoadSoSColors.critical,
        ),
      );
    }
    setState(() {});
  }

  void _startRideSimulation() {
    _rideTimer?.cancel();
    _rideElapsedSeconds = 0;
    _rideSimulatedSpeed = 52.0;
    _rideSimulatedDistance = 0.0;

    _rideTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !globalDetectionEngine.isPaused) {
        setState(() {
          _rideElapsedSeconds++;
          final double drift = (DateTime.now().millisecond % 5) - 2.0;
          _rideSimulatedSpeed = (_rideSimulatedSpeed + drift).clamp(40.0, 80.0);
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
                  ? 'Demo Command Deck active (tap settings/logo to dismiss)' 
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
    return Scaffold(
      backgroundColor: RoadSoSColors.bgDeepDark,
      bottomNavigationBar: _buildBottomNavigationBar(),
      body: Stack(
        children: [
          // Background Canvas Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [RoadSoSColors.bgDeepDark, Color(0xFF070B16)],
              ),
            ),
          ),

          // Ambience glow
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _getRoleThemeColor().withOpacity(0.06),
                    blurRadius: 80,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),

          // Main contents based on active role & index
          SafeArea(
            child: Column(
              children: [
                _buildHeaderAppbar(),
                Expanded(
                  child: _buildRoleTabBody(),
                ),
              ],
            ),
          ),

          // Hidden simulator command console
          if (_showDemoDeck)
            _buildDemoDeckDrawer(),

          // Rider overlay state screens (Countdown & Alert Sent)
          if (_currentRole == UserRole.rider && _emergencyState != EmergencyState.idle)
            _buildAccidentResponseScreens(),

          // Volunteer overlay incoming incident
          if (_currentRole == UserRole.volunteer && _showSimulatedIncidentRequest)
            _buildVolunteerIncomingOverlay(),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  DYNAMIC NAVIGATION & TAB ROUTER
  // ─────────────────────────────────────────────

  Widget _buildBottomNavigationBar() {
    switch (_currentRole) {
      case UserRole.rider:
        return NavigationBar(
          selectedIndex: _riderTabIndex,
          onDestinationSelected: (index) => setState(() => _riderTabIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.directions_bike_rounded),
              selectedIcon: Icon(Icons.directions_bike_rounded, color: RoadSoSColors.critical),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(Icons.history_rounded, color: RoadSoSColors.critical),
              label: 'Incidents',
            ),
            NavigationDestination(
              icon: Icon(Icons.medical_services_rounded),
              selectedIcon: Icon(Icons.medical_services_rounded, color: RoadSoSColors.critical),
              label: 'Medical ID',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_rounded),
              selectedIcon: Icon(Icons.settings_rounded, color: RoadSoSColors.critical),
              label: 'Settings',
            ),
          ],
        );

      case UserRole.volunteer:
        return NavigationBar(
          selectedIndex: _volunteerTabIndex,
          onDestinationSelected: (index) => setState(() => _volunteerTabIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.volunteer_activism_rounded),
              selectedIcon: Icon(Icons.volunteer_activism_rounded, color: RoadSoSColors.volunteerPurple),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_rounded),
              selectedIcon: Icon(Icons.assignment_rounded, color: RoadSoSColors.volunteerPurple),
              label: 'Missions',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_rounded),
              selectedIcon: Icon(Icons.settings_rounded, color: RoadSoSColors.volunteerPurple),
              label: 'Settings',
            ),
          ],
        );

      case UserRole.dispatcher:
        return NavigationBar(
          selectedIndex: _dispatcherTabIndex,
          onDestinationSelected: (index) => setState(() => _dispatcherTabIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_customize_rounded),
              selectedIcon: Icon(Icons.dashboard_customize_rounded, color: RoadSoSColors.warning),
              label: 'Command Center',
            ),
            NavigationDestination(
              icon: Icon(Icons.radar_rounded),
              selectedIcon: Icon(Icons.radar_rounded, color: RoadSoSColors.warning),
              label: 'Volunteer Radar',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_rounded),
              selectedIcon: Icon(Icons.settings_rounded, color: RoadSoSColors.warning),
              label: 'Settings',
            ),
          ],
        );
    }
  }

  Widget _buildRoleTabBody() {
    switch (_currentRole) {
      case UserRole.rider:
        switch (_riderTabIndex) {
          case 0:
            return _buildRiderHomeView();
          case 1:
            return _buildRiderHistoryView();
          case 2:
            return const MedicalIDScreen(isReadOnly: false);
          case 3:
            return _buildSettingsView();
          default:
            return _buildRiderHomeView();
        }
      case UserRole.volunteer:
        switch (_volunteerTabIndex) {
          case 0:
            return _buildVolunteerDashboardView();
          case 1:
            return _buildVolunteerMissionsView();
          case 2:
            return _buildSettingsView();
          default:
            return _buildVolunteerDashboardView();
        }
      case UserRole.dispatcher:
        switch (_dispatcherTabIndex) {
          case 0:
            return _buildDispatcherConsoleView();
          case 1:
            return _buildDispatcherVolunteersView();
          case 2:
            return _buildSettingsView();
          default:
            return _buildDispatcherConsoleView();
        }
    }
  }

  Color _getRoleThemeColor() {
    switch (_currentRole) {
      case UserRole.rider:
        return RoadSoSColors.critical;
      case UserRole.volunteer:
        return RoadSoSColors.volunteerPurple;
      case UserRole.dispatcher:
        return RoadSoSColors.warning;
    }
  }

  // ─────────────────────────────────────────────
  //  TOP BAR APP APPBAR
  // ─────────────────────────────────────────────

  Widget _buildHeaderAppbar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Logo & Name + Tap-for-Backdoor
          GestureDetector(
            onTap: _onLogoTapped,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _getRoleThemeColor().withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    _currentRole == UserRole.rider 
                        ? Icons.emergency_rounded 
                        : (_currentRole == UserRole.volunteer ? Icons.shield_rounded : Icons.admin_panel_settings_rounded),
                    color: _getRoleThemeColor(),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Road',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'SOS',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            color: RoadSoSColors.critical,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _currentRole == UserRole.rider
                          ? 'INTELLIGENT RIDER GUARD'
                          : (_currentRole == UserRole.volunteer ? 'PROXIMITY VOLUNTEER' : 'EMERGENCY DISPATCHER'),
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        color: _getRoleThemeColor(),
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Dynamic Role Switcher dropdown next to settings shortcut
          Row(
            children: [
              PopupMenuButton<UserRole>(
                tooltip: 'Switch User Role',
                offset: const Offset(0, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                color: RoadSoSColors.bgElevatedDark,
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: UserRole.rider,
                    child: Text('Rider Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                  const PopupMenuItem(
                    value: UserRole.volunteer,
                    child: Text('Volunteer Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                  const PopupMenuItem(
                    value: UserRole.dispatcher,
                    child: Text('Dispatcher Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ],
                onSelected: (UserRole role) {
                  setState(() {
                    _currentRole = role;
                    _riderTabIndex = 0;
                    _volunteerTabIndex = 0;
                    _dispatcherTabIndex = 0;
                    _stopRideSimulation();
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Switched to ${role.name.toUpperCase()} Mode'),
                      backgroundColor: _getRoleThemeColor(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      Text(
                        _currentRole.name.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _getRoleThemeColor(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_drop_down, size: 16, color: Colors.white70),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Simulated Lock Screen Entry Button
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.05),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.lock_outline_rounded, size: 18, color: Colors.white70),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SimulatedLockScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  ROLE 1: RIDER LAYOUT (SCREEN 1)
  // ─────────────────────────────────────────────

  Widget _buildRiderHomeView() {
    final isEngineListening = globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;
    final hasGPS = _currentPosition != null;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          // Subtitle Tagline
          const Text(
            'RoadSOS Protection',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Autonomous crash safety & emergency response loops.',
            style: TextStyle(
              fontSize: 14,
              color: RoadSoSColors.textSecondaryDark,
            ),
          ),
          
          // Large centered Pulse Hero Shield (Screen 1 mock matching)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Column(
                children: [
                  SosPulseShield(
                    isListening: isEngineListening,
                    onTap: _toggleMonitoring,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isEngineListening ? RoadSoSColors.success : Colors.white24,
                          boxShadow: [
                            if (isEngineListening)
                              BoxShadow(
                                color: RoadSoSColors.success.withOpacity(0.5),
                                blurRadius: 8,
                                spreadRadius: 2,
                              )
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isEngineListening ? 'System Active' : 'System Dormant',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isEngineListening ? Colors.white : Colors.white38,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isEngineListening ? 'Monitoring for accidents' : 'Shield calibration dormant',
                    style: const TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark),
                  ),
                ],
              ),
            ),
          ),

          // Primary monitoring button
          SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isEngineListening ? const Color(0xFF1E253F) : RoadSoSColors.critical,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                elevation: 4,
              ),
              icon: Icon(isEngineListening ? Icons.pause_rounded : Icons.play_arrow_rounded),
              label: Text(
                isEngineListening ? 'PAUSE PROTECTION' : 'START MONITORING',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5),
              ),
              onPressed: _toggleMonitoring,
            ),
          ),
          const SizedBox(height: 12),
          // Quick Switcher Volunteer Link
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: const BorderSide(color: Colors.white24),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              onPressed: () {
                setState(() {
                  _currentRole = UserRole.volunteer;
                  _volunteerTabIndex = 0;
                });
              },
              child: const Text(
                'Become a Volunteer',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),

          const SizedBox(height: 28),

          // Safety Modules heading
          const Text(
            'SAFETY MODULES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: RoadSoSColors.textSecondaryDark,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),

          // Safety cards list matching mock (Sensors, Location, Contacts)
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: RoadSoSColors.tealDim,
                    child: const Icon(Icons.sensors_rounded, color: RoadSoSColors.success, size: 20),
                  ),
                  title: const Text('Sensors', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                  subtitle: Text(isEngineListening ? 'All systems normal' : 'Monitoring calibration off', style: const TextStyle(fontSize: 12, color: RoadSoSColors.textSecondaryDark)),
                  trailing: const Icon(Icons.check_circle_rounded, color: RoadSoSColors.success, size: 20),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: hasGPS ? RoadSoSColors.tealDim : RoadSoSColors.amberDim,
                    child: Icon(Icons.location_on_rounded, color: hasGPS ? RoadSoSColors.success : RoadSoSColors.warning, size: 20),
                  ),
                  title: const Text('Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                  subtitle: Text(hasGPS ? 'Tracking active' : 'Searching GPS lock...', style: const TextStyle(fontSize: 12, color: RoadSoSColors.textSecondaryDark)),
                  trailing: hasGPS 
                      ? const Icon(Icons.check_circle_rounded, color: RoadSoSColors.success, size: 20)
                      : const Icon(Icons.hourglass_empty_rounded, color: RoadSoSColors.warning, size: 20),
                  onTap: hasGPS ? null : _requestLocationPermission,
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: RoadSoSColors.redDim,
                    child: Icon(Icons.contacts_rounded, color: RoadSoSColors.critical, size: 18),
                  ),
                  title: const Text('Contacts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                  subtitle: const Text('3 emergency contacts verified', style: TextStyle(fontSize: 12, color: RoadSoSColors.textSecondaryDark)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
                  onTap: () => setState(() => _riderTabIndex = 2), // Nav to Medical ID profile
                ),
              ],
            ),
          ),
          
          if (isEngineListening) ...[
            const SizedBox(height: 20),
            // Trip Telemetry banner
            const Text(
              'LIVE TRIP LOGS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: RoadSoSColors.textSecondaryDark, letterSpacing: 1.0),
            ),
            const SizedBox(height: 10),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ACTIVE RIDE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      Text(
                        _formatElapsedTime(_rideElapsedSeconds),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('SIMULATED SPEED', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      Text(
                        '${_rideSimulatedSpeed.toStringAsFixed(0)} km/h',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('DISTANCE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      Text(
                        '${_rideSimulatedDistance.toStringAsFixed(2)} km',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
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

  Widget _buildRiderHistoryView() {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: 3,
      itemBuilder: (context, index) {
        final dates = ['May 30, 2026', 'May 24, 2026', 'May 10, 2026'];
        final times = ['14:02 PM', '19:15 PM', '08:44 AM'];
        final alerts = ['Critical Alert Dispatched', 'Deceleration Trigger (De-escalated)', 'Emergency Calibration Event'];
        final colors = [RoadSoSColors.critical, RoadSoSColors.warning, RoadSoSColors.success];

        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors[index].withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.crisis_alert_rounded, color: colors[index], size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(alerts[index], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text('${dates[index]} • ${times[index]}', style: const TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white30),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  ROLE 2: VOLUNTEER LAYOUT (SCREEN 4)
  // ─────────────────────────────────────────────

  Widget _buildVolunteerDashboardView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            'Volunteer Dashboard',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
          ),
          const SizedBox(height: 4),
          const Text('Scan nearby telemetry coordinate broadcasts to rescue riders.', style: TextStyle(fontSize: 14, color: RoadSoSColors.textSecondaryDark)),
          const SizedBox(height: 20),

          // Status Availability Toggle Banner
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
                              blurRadius: 8,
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
                          _helperModeActive ? 'DUTY: ACTIVE' : 'DUTY: OFFLINE',
                          style: TextStyle(
                            fontSize: 14, 
                            fontWeight: FontWeight.w900, 
                            color: _helperModeActive ? Colors.white : Colors.white54,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Available for Response',
                          style: TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark),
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
                          content: Text('Cannot activate Volunteer Mode without GPS coordinates.'),
                          backgroundColor: RoadSoSColors.critical,
                        ),
                      );
                      return;
                    }

                    setState(() {
                      _helperModeActive = val;
                      if (!val) {
                        _activeVolunteerMission = false;
                        _showSimulatedIncidentRequest = false;
                      }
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

          // Statistics Grid (Lives Assisted, Rating, Resp. Time)
          Row(
            children: [
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      const Text('ASSISTS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark, letterSpacing: 0.5)),
                      const SizedBox(height: 6),
                      Text('$_helperAssistsCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: RoadSoSColors.volunteerPurple)),
                      const SizedBox(height: 2),
                      const Text('Lives Saved', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondaryDark)),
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
                      const Text('RATING', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark, letterSpacing: 0.5)),
                      const SizedBox(height: 6),
                      Text('$_helperReputation', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: RoadSoSColors.warning)),
                      const SizedBox(height: 2),
                      const Text('Reputation', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondaryDark)),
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
                      const Text('RESP. TIME', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark, letterSpacing: 0.5)),
                      const SizedBox(height: 6),
                      const Text('3.4m', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: RoadSoSColors.success)),
                      const SizedBox(height: 2),
                      const Text('Average', style: TextStyle(fontSize: 9, color: RoadSoSColors.textSecondaryDark)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Map & Proximity radar dashboard components
          const Text(
            'PROXIMITY MISSION RADAR',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: RoadSoSColors.textSecondaryDark, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),

          if (_activeVolunteerMission)
            _buildActiveMissionTracker()
          else
            _buildVolunteerRadarStatus(),
          
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildVolunteerRadarStatus() {
    return Column(
      children: [
        const LiveMapPreview(height: 220, showDirections: false),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                _helperModeActive ? Icons.radar_rounded : Icons.radar_outlined,
                color: _helperModeActive ? RoadSoSColors.volunteerPurple : Colors.white24,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _helperModeActive ? 'Proximity radar scanning...' : 'Proximity radar dormant',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _helperModeActive 
                          ? 'Checking local Geohash cells for crash alerts' 
                          : 'Go online to sync Geohash coordinates.',
                      style: const TextStyle(fontSize: 10, color: RoadSoSColors.textSecondaryDark),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveMissionTracker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live routing preview
        const LiveMapPreview(height: 220, showDirections: true),
        const SizedBox(height: 12),
        
        GlassCard(
          padding: const EdgeInsets.all(20),
          borderColor: RoadSoSColors.volunteerPurple.withOpacity(0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.directions_run_rounded, color: RoadSoSColors.volunteerPurple, size: 20),
                      SizedBox(width: 8),
                      Text('ACTIVE RESPONSE MISSION', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: RoadSoSColors.volunteerPurple.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _activeMissionStatus,
                      style: const TextStyle(color: RoadSoSColors.volunteerPurple, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Target Victim: NH48, Koyambedu, Chennai', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 4),
              const Text('Distance: ~150m away  |  ETA: ~2 minutes', style: TextStyle(fontSize: 12, color: RoadSoSColors.textSecondaryDark)),
              const SizedBox(height: 20),
              
              if (_activeMissionStatus == 'ASSIGNED')
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RoadSoSColors.volunteerPurple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      setState(() {
                        _activeMissionStatus = 'ON_SCENE';
                      });
                    },
                    child: const Text('I HAVE ARRIVED ON SCENE', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                )
              else if (_activeMissionStatus == 'ON_SCENE')
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RoadSoSColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      setState(() {
                        _activeVolunteerMission = false;
                        _activeMissionStatus = 'ASSIGNED';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Thank you! Mission completed successfully.'),
                          backgroundColor: RoadSoSColors.success,
                        ),
                      );
                    },
                    child: const Text('MARK MISSION COMPLETED', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _activeVolunteerMission = false;
                      _activeMissionStatus = 'ASSIGNED';
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Response mission aborted.')),
                    );
                  },
                  child: const Text('Abort Response', style: TextStyle(color: Colors.white38)),
                ),
              )
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVolunteerMissionsView() {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: 4,
      itemBuilder: (context, index) {
        final dates = ['May 30, 2026', 'May 20, 2026', 'May 08, 2026', 'Apr 18, 2026'];
        final locations = ['NH48, Chennai', 'IIT Madras Campus', 'Velachery Road', 'Guindy Highway'];
        final status = ['Completed', 'Completed', 'Aborted', 'Completed'];
        final colors = [RoadSoSColors.success, RoadSoSColors.success, Colors.white24, RoadSoSColors.success];

        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RoadSoSColors.volunteerPurple.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.done_all_rounded, color: RoadSoSColors.volunteerPurple, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(locations[index], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text(dates[index], style: const TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors[index].withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    status[index],
                    style: TextStyle(color: colors[index] == Colors.white24 ? Colors.white70 : colors[index], fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  ROLE 3: DISPATCHER LAYOUT
  // ─────────────────────────────────────────────

  Widget _buildDispatcherConsoleView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            'Command Center',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
          ),
          const SizedBox(height: 4),
          const Text('Real-time incident dispatch orchestration portal.', style: TextStyle(fontSize: 14, color: RoadSoSColors.textSecondaryDark)),
          const SizedBox(height: 20),

          // Status details grid (Total alerts, Dispatchers, Online volunteers)
          Row(
            children: [
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Text('ACTIVE ALERTS', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      Text('${_dispatcherIncidents.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: RoadSoSColors.critical)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Text('RESPONDERS', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      const Text('18 Active', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Text('VOLUNTEERS', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: RoadSoSColors.textMutedDark)),
                      const SizedBox(height: 4),
                      Text('${_dispatcherVolunteers.length} Online', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: RoadSoSColors.success)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Central network map
          const Text(
            'LIVE INCIDENT AREA MAP',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: RoadSoSColors.textSecondaryDark, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),
          const LiveMapPreview(height: 220, showDirections: false),

          const SizedBox(height: 24),

          // Active Incidents Feed
          const Text(
            'INCOMING TELEMETRY ALERTS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: RoadSoSColors.textSecondaryDark, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),

          if (_dispatcherIncidents.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(24),
              child: const Center(
                child: Text('No active incident reports in safety grids.', style: TextStyle(color: Colors.white30, fontSize: 13)),
              ),
            )
          else
            ..._dispatcherIncidents.map((incident) => _buildDispatcherIncidentCard(incident)),
            
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildDispatcherIncidentCard(Map<String, dynamic> incident) {
    final List<String> dispatched = List<String>.from(incident['dispatched'] ?? []);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: RoadSoSColors.critical.withOpacity(0.3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.circle, color: RoadSoSColors.critical, size: 10),
                    const SizedBox(width: 8),
                    Text(
                      'INCIDENT ID: ${incident['id']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: RoadSoSColors.critical.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    incident['severity'],
                    style: const TextStyle(color: RoadSoSColors.critical, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(incident['location'], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 2),
            Text('Coords: ${incident['coords']}  •  Confidence: ${(incident['confidence'] * 100).toInt()}%', style: const TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark)),
            
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 14),
            
            // Resources state
            Row(
              children: [
                const Text('DISPATCHED: ', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: RoadSoSColors.textSecondaryDark)),
                const SizedBox(width: 8),
                if (dispatched.isEmpty)
                  const Text('NONE', style: TextStyle(fontSize: 10, color: Colors.white30, fontWeight: FontWeight.bold))
                else
                  ...dispatched.map((res) => Padding(
                    padding: const EdgeInsets.only(right: 6.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: res == 'Ambulance' ? RoadSoSColors.success.withOpacity(0.15) : Colors.blue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        res.toUpperCase(),
                        style: TextStyle(color: res == 'Ambulance' ? RoadSoSColors.success : Colors.blue, fontSize: 8, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )),
              ],
            ),
            const SizedBox(height: 16),
            
            // Dispatch resource buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dispatched.contains('Ambulance') ? Colors.white10 : RoadSoSColors.success,
                      foregroundColor: dispatched.contains('Ambulance') ? Colors.white24 : Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.medical_services_outlined, size: 16),
                    label: const Text('AMBULANCE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    onPressed: dispatched.contains('Ambulance') ? null : () {
                      setState(() {
                        dispatched.add('Ambulance');
                        incident['dispatched'] = dispatched;
                        SocketService().emit('dispatch_resource', {'incidentId': incident['id'], 'type': 'ambulance'});
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dispatched.contains('Police') ? Colors.white10 : Colors.blue,
                      foregroundColor: dispatched.contains('Police') ? Colors.white24 : Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.local_police_outlined, size: 16),
                    label: const Text('POLICE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    onPressed: dispatched.contains('Police') ? null : () {
                      setState(() {
                        dispatched.add('Police');
                        incident['dispatched'] = dispatched;
                        SocketService().emit('dispatch_resource', {'incidentId': incident['id'], 'type': 'police'});
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.05),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.all(12),
                  ),
                  icon: const Icon(Icons.check_circle_outline_rounded, color: RoadSoSColors.success),
                  onPressed: () {
                    setState(() {
                      _dispatcherIncidents.removeWhere((item) => item['id'] == incident['id']);
                      SocketService().emit('update_status', {'incidentId': incident['id'], 'status': 'RESOLVED'});
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Incident marked RESOLVED in database.'), backgroundColor: RoadSoSColors.success),
                    );
                  },
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildDispatcherVolunteersView() {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: _dispatcherVolunteers.length,
      itemBuilder: (context, index) {
        final volunteer = _dispatcherVolunteers[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: RoadSoSColors.warning.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.radar_rounded, color: RoadSoSColors.warning, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(volunteer['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text('Status: ${volunteer['status']} • Proximity: ${volunteer['distance']}', style: const TextStyle(fontSize: 11, color: RoadSoSColors.textSecondaryDark)),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: RoadSoSColors.success,
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  GENERAL SETTINGS TAB VIEW
  // ─────────────────────────────────────────────

  Widget _buildSettingsView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'System Configurations',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 18),
          
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.vibration_rounded, color: Colors.white70),
                  title: const Text('Sensor Calibration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                  subtitle: const Text('Baseline motorcycle G-calibrator settings', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white30),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_active_rounded, color: Colors.white70),
                  title: const Text('Failsafe Alert Volume', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                  subtitle: const Text('Text-to-speech alarm broadcasts', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white30),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.security_rounded, color: Colors.white70),
                  title: const Text('Privacy Guidelines', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                  subtitle: const Text('Geohash indexing rules & permissions', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white30),
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          
          // Clear visual branding version
          Center(
            child: Column(
              children: [
                Text(
                  'RoadSOS Sentinel Client v1.0.8',
                  style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.2)),
                ),
                const SizedBox(height: 4),
                Text(
                  'IIT Madras Road Safety Hackathon 2026',
                  style: TextStyle(fontSize: 9, color: Colors.white.withOpacity(0.15)),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  SECRET FLOATING SIMULATOR DRAWER (BACKDOOR)
  // ─────────────────────────────────────────────

  Widget _buildDemoDeckDrawer() {
    return Positioned(
      bottom: 20,
      left: 16,
      right: 16,
      child: GlassCard(
        borderColor: RoadSoSColors.warning.withOpacity(0.4),
        fillColor: const Color(0xF2090E1A),
        padding: const EdgeInsets.all(18),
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
                    Text('SIMULATOR DEMO DRAWER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16, color: Colors.white54),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() => _showDemoDeck = false),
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
                      side: const BorderSide(color: RoadSoSColors.warning),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      globalDetectionEngine.simulateEvent(EngineEvent.inactivityWarning);
                    },
                    child: const Text('MINOR TRIGGER', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RoadSoSColors.critical,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      if (_currentRole == UserRole.volunteer) {
                        setState(() {
                          _showSimulatedIncidentRequest = true;
                        });
                      } else {
                        globalDetectionEngine.simulateEvent(
                          EngineEvent.accidentDetected,
                          magnitude: 0.88,
                        );
                      }
                    },
                    child: Text(
                      _currentRole == UserRole.volunteer ? 'TRIGGER INCIDENT' : 'CRITICAL CRASH',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            if (_currentRole == UserRole.dispatcher) ...[
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RoadSoSColors.warning,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  setState(() {
                    _dispatcherIncidents.add({
                      'id': 'incident_${100 + _dispatcherIncidents.length + 1}',
                      'location': 'Velachery Main Rd, Chennai',
                      'coords': '12.9801° N, 80.2224° E',
                      'confidence': 0.89,
                      'severity': 'HIGH',
                      'status': 'ACTIVE',
                      'dispatched': <String>[],
                    });
                  });
                },
                child: const Text('SIMULATE NEW DISPATCH REPORT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white38),
              onPressed: () {
                globalDetectionEngine.reset();
                setState(() {
                  _confidenceScore = 0.0;
                  _latestEngineEvent = null;
                  _showSimulatedIncidentRequest = false;
                  _activeVolunteerMission = false;
                  _emergencyState = EmergencyState.idle;
                  _initDispatcherMockData();
                });
              },
              icon: const Icon(Icons.refresh_rounded, size: 14),
              label: const Text('RESET EVERYTHING', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  RIDER FULLSCREEN OVERLAY (SCREENS 2 & 3)
  // ─────────────────────────────────────────────

  Widget _buildAccidentResponseScreens() {
    if (_emergencyState == EmergencyState.countdown) {
      // SCREEN 2: ACCIDENT DETECTED
      return Positioned.fill(
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
            child: Container(
              color: const Color(0xEC0B1020), // premium blur dark bg
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Spacer(),
                      // Glowing Warning Triangle
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: RoadSoSColors.critical.withOpacity(0.12),
                          shape: BoxShape.circle,
                          border: Border.all(color: RoadSoSColors.critical.withOpacity(0.4), width: 1.5),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: RoadSoSColors.critical,
                          size: 68,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Possible Accident Detected',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Verifying impact and inactivity signals',
                        style: TextStyle(fontSize: 14, color: RoadSoSColors.textSecondaryDark),
                      ),
                      const Spacer(),

                      // Animated countdown ring
                      CountdownRing(
                        remainingSeconds: _remainingSeconds,
                        progress: _countdownProgress,
                        color: RoadSoSColors.critical,
                      ),
                      
                      const Spacer(),
                      
                      // Checklist items showing active signals
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(24),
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
                      
                      const Spacer(),
                      const Text(
                        'If you are safe, please cancel the alert',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.white54),
                      ),
                      const SizedBox(height: 16),
                      
                      // CTA Button
                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RoadSoSColors.critical,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            elevation: 6,
                          ),
                          onPressed: () {
                            globalEmergencyService.cancelEmergency();
                          },
                          child: const Text(
                            'I\'m Safe, Cancel Alert',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      // SCREEN 3: ALERT SENT
      return Positioned.fill(
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
            child: Container(
              color: const Color(0xEC0B1020),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Header with close
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Alert Sent',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white30),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white60),
                            onPressed: () {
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
                      const Spacer(),

                      // Success Animation Ring
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: RoadSoSColors.success.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: RoadSoSColors.success,
                          size: 72,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Help is on the way!',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: RoadSoSColors.success,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          'Your location and alert have been shared with emergency contacts and nearby helpers.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: RoadSoSColors.textSecondaryDark, height: 1.4),
                        ),
                      ),
                      
                      const Spacer(),

                      // Checklist stats card
                      GlassCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildAlertSentDetailRow(Icons.people_rounded, 'Emergency Contacts', '3 Notified'),
                            const Divider(height: 16),
                            _buildAlertSentDetailRow(Icons.radar_rounded, 'Nearby Helpers', '12 Notified'),
                            const Divider(height: 16),
                            _buildAlertSentDetailRow(Icons.location_on_rounded, 'Live Location', 'Sharing Active'),
                          ],
                        ),
                      ),
                      
                      const Spacer(),

                      // Mock Vector Map Preview (NH48 Chennai pin)
                      const LiveMapPreview(height: 130, showDirections: false),
                      const SizedBox(height: 12),
                      
                      // Address panel
                      Row(
                        children: [
                          const Icon(Icons.circle, color: RoadSoSColors.success, size: 8),
                          const SizedBox(width: 8),
                          const Text('Sharing Live Location', style: TextStyle(color: RoadSoSColors.success, fontSize: 10, fontWeight: FontWeight.bold)),
                          const Spacer(),
                          Text(
                            _plusCode.split('|').last.trim().replaceAll('📍 ', ''),
                            style: const TextStyle(color: Colors.white30, fontSize: 9),
                          )
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'NH48, Koyambedu, Chennai,\nTamil Nadu 600107, India',
                          style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.3),
                        ),
                      ),
                      
                      const Spacer(),

                      // Share Location button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F263E),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            side: const BorderSide(color: Colors.white10),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 16),
                          label: const Text('Share Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          onPressed: () {},
                        ),
                      ),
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

  Widget _buildAlertSentDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.white60, size: 18),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 13, color: Colors.white70)),
        const SizedBox(width: 8),
        const Icon(Icons.check_circle_rounded, color: RoadSoSColors.success, size: 16),
      ],
    );
  }

  // ─────────────────────────────────────────────
  //  VOLUNTEER INCIDENT OVERLAY (SCREEN 5)
  // ─────────────────────────────────────────────

  Widget _buildVolunteerIncomingOverlay() {
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: GlassCard(
        borderColor: RoadSoSColors.critical.withOpacity(0.5),
        fillColor: const Color(0xFC11080E), // Red-tinged dark card
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: RoadSoSColors.critical, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'ACCIDENT DETECTED NEARBY',
                      style: TextStyle(color: RoadSoSColors.critical, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: RoadSoSColors.critical,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'CRITICAL',
                    style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                  ),
                )
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Critical Accident Nearby',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 6),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Distance: 150m', style: TextStyle(color: Colors.white70, fontSize: 13)),
                Text('ETA: 2 minutes', style: TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white60,
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      setState(() {
                        _showSimulatedIncidentRequest = false;
                      });
                    },
                    child: const Text('Decline', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RoadSoSColors.critical,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      setState(() {
                        _showSimulatedIncidentRequest = false;
                        _activeVolunteerMission = true;
                        _activeMissionStatus = 'ASSIGNED';
                      });
                    },
                    child: const Text('Accept Response', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
