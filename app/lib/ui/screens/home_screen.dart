import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/main.dart';
import 'package:roadsos_app/accident_detection/events/event_dispatcher.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/services/plus_code_service.dart';
import 'package:roadsos_app/helper_network/location_index_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  Position? _currentPosition;
  String _plusCode = 'Awaiting...';
  double _accelMagnitude = 0;
  double _gyroMagnitude = 0;

  @override
  void initState() {
    super.initState();
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      _initLocationAndSensors();
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _accelSub?.cancel();
    _gyroSub?.cancel();
    super.dispose();
  }

  Future<void> _initLocationAndSensors() async {
    _startSensorStreams();
    await _initLocation();
  }

  Future<void> _initLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) return;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) return;

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _plusCode = PlusCodeService.encode(position.latitude, position.longitude);
        });
      }
    } catch (_) {}

    _startLocationUpdates();
  }

  void _startSensorStreams() {
    _accelSub = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen((event) {
      if (mounted) {
        setState(() {
          _accelMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z) / 9.81;
        });
      }
    });
    _gyroSub = gyroscopeEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen((event) {
      if (mounted) {
        setState(() {
          _gyroMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z) * (180 / pi);
        });
      }
    });
  }

  void _startLocationUpdates() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      ),
    ).listen((position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _plusCode = PlusCodeService.encode(position.latitude, position.longitude);
        });
      }
    });
  }

  void _toggleMonitoring() {
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      globalDetectionEngine.pause();
      _stopSensors();
    } else if (globalDetectionEngine.isPaused) {
      globalDetectionEngine.resume();
      _initLocationAndSensors();
    } else {
      globalDetectionEngine.start();
      _initLocationAndSensors();
    }
    setState(() {});
  }

  void _stopSensors() {
    _accelSub?.cancel();
    _accelSub = null;
    _gyroSub?.cancel();
    _gyroSub = null;
    _positionSub?.cancel();
    _positionSub = null;
    setState(() {
      _accelMagnitude = 0;
      _gyroMagnitude = 0;
      _currentPosition = null;
      _plusCode = 'Awaiting...';
    });
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _getUserName() {
    final name = MedicalIDService().profile.fullName;
    if (name.isNotEmpty) return name.split(' ').first;
    return AuthService().currentUser?.displayName?.split(' ').first ?? 'User';
  }

  @override
  Widget build(BuildContext context) {
    final isMonitoring =
        globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;

    return Scaffold(
      backgroundColor: LifePulseColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // App bar
              SliverAppBar(
                floating: true,
                backgroundColor: LifePulseColors.surface.withValues(alpha: 0.8),
                surfaceTintColor: Colors.transparent,
                title: Row(
                  children: [
                    const Icon(Icons.security, color: LifePulseColors.primary, size: 28),
                    const SizedBox(width: 8),
                    RichText(
                      text: const TextSpan(
                        children: [
                          TextSpan(
                            text: 'Safe',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              fontSize: 22,
                              color: LifePulseColors.primary,
                            ),
                          ),
                          TextSpan(
                            text: 'Pulse',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              fontSize: 22,
                              color: LifePulseColors.secondaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    onPressed: () {
                      globalDetectionEngine.simulateEvent(
                        EngineEvent.accidentDetected,
                        magnitude: 0.95,
                      );
                    },
                    icon: const Icon(Icons.sos, color: LifePulseColors.secondary, size: 24),
                  ),
                ],
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: 16),

                    // Greeting
                    Text(
                      'SYSTEM ONLINE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_getGreeting()}, ${_getUserName()}',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: LifePulseColors.primary,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Protection Active Card
                    _buildProtectionCard(isMonitoring),

                    const SizedBox(height: 24),

                    // Live Sensors
                    _buildSensorSection(isMonitoring),

                    const SizedBox(height: 24),

                    // Quick Stats
                    _buildQuickStats(),

                    const SizedBox(height: 24),

                    // Recent Activity
                    _buildRecentActivity(),

                    const SizedBox(height: 100),
                  ]),
                ),
              ),
            ],
          ),

          // SOS FAB
          Positioned(
            bottom: 16,
            right: 20,
            child: GestureDetector(
              onTap: () {
                globalDetectionEngine.simulateEvent(
                  EngineEvent.accidentDetected,
                  magnitude: 0.95,
                );
              },
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: LifePulseColors.secondaryContainer,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: LifePulseColors.secondaryContainer.withValues(alpha: 0.4),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.sos, color: Colors.white, size: 28),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProtectionCard(bool isMonitoring) {
    return GlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          GestureDetector(
            onTap: _toggleMonitoring,
            child: SosPulseShield(isListening: isMonitoring, onTap: _toggleMonitoring),
          ),
          const SizedBox(height: 16),
          Text(
            isMonitoring ? 'PROTECTION ACTIVE' : 'PROTECTION INACTIVE',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: LifePulseColors.primary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isMonitoring) ...[
                const StatusDotLive(color: LifePulseColors.tertiaryFixedDim),
                const SizedBox(width: 8),
                Text(
                  'SURVEILLANCE LIVE',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: LifePulseColors.tertiaryFixedDim,
                    letterSpacing: 0.7,
                  ),
                ),
              ] else ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'TAP SHIELD TO ACTIVATE',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSensorSection(bool isMonitoring) {
    final hasAccel = _accelSub != null && _accelMagnitude > 0;
    final hasGyro = _gyroSub != null;
    final hasGps = _currentPosition != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Live Sensors',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: LifePulseColors.onSurface,
              ),
            ),
            Text(
              isMonitoring ? (hasAccel ? 'Live' : 'Starting...') : 'Inactive',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildSensorTile(
                icon: Icons.speed,
                label: 'Accelerometer',
                value: hasAccel ? '${_accelMagnitude.toStringAsFixed(2)} G' : '--',
                isLive: hasAccel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSensorTile(
                icon: Icons.explore,
                label: 'Gyroscope',
                value: hasGyro ? '${_gyroMagnitude.toStringAsFixed(2)} d/s' : '--',
                isLive: hasGyro,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildSensorTile(
                icon: Icons.speed_outlined,
                label: 'Speed',
                value: hasGps
                    ? '${(_currentPosition!.speed * 3.6).toStringAsFixed(1)} km/h'
                    : '--',
                isLive: hasGps,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSensorTile(
                icon: Icons.location_on,
                label: 'GPS',
                value: hasGps ? 'Precise' : (isMonitoring ? 'Acquiring...' : 'Offline'),
                isLive: hasGps,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSensorTile({
    required IconData icon,
    required String label,
    required String value,
    required bool isLive,
  }) {
    return GlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: LifePulseColors.onSurfaceVariant, size: 22),
              if (isLive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: LifePulseColors.tertiaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: LifePulseColors.tertiaryContainer,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: LifePulseColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            icon: Icons.notifications_active,
            value: '${MedicalIDService().profile.contacts.length}',
            label: 'Emergency Contacts',
            iconBgColor: LifePulseColors.secondaryContainer.withValues(alpha: 0.1),
            iconColor: LifePulseColors.secondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.history,
            value: 'None',
            label: 'Last Incident',
            iconBgColor: LifePulseColors.surfaceContainerHighest,
            iconColor: LifePulseColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color iconBgColor,
    required Color iconColor,
  }) {
    return GlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    color: LifePulseColors.primary,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: LifePulseColors.onSurface,
              ),
            ),
            Text(
              'View All',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassCard(
          borderRadius: 16,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _buildActivityItem(
                icon: Icons.shield,
                iconBg: LifePulseColors.surfaceContainerHighest,
                iconColor: LifePulseColors.onSurfaceVariant,
                title: 'Protection Started',
                subtitle: 'Today -- System initialized',
                showDivider: true,
              ),
              _buildActivityItem(
                icon: Icons.person,
                iconBg: LifePulseColors.surfaceContainerHighest,
                iconColor: LifePulseColors.onSurfaceVariant,
                title: 'Profile Updated',
                subtitle: 'Medical ID configured',
                showDivider: false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActivityItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool showDivider,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: LifePulseColors.primary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.4),
                size: 20,
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: LifePulseColors.outlineVariant.withValues(alpha: 0.2),
            indent: 70,
          ),
      ],
    );
  }
}
