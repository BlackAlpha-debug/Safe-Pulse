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
import 'package:roadsos_app/ui/shared_app_bar.dart';
import 'package:roadsos_app/ui/language.dart';

class HomeScreen extends StatefulWidget {
  final bool isActive;
  const HomeScreen({super.key, this.isActive = true});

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
  DateTime _lastSensorUiUpdate = DateTime.now();
  static const _sensorUiInterval = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
    if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
      _initLocationAndSensors();
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      if (globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused) {
        _initLocationAndSensors();
      }
    } else if (!widget.isActive && oldWidget.isActive) {
      _accelSub?.cancel();
      _accelSub = null;
      _gyroSub?.cancel();
      _gyroSub = null;
      _positionSub?.cancel();
      _positionSub = null;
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
      _accelMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z) / 9.81;
      _maybeUpdateSensorUi();
    });
    _gyroSub = gyroscopeEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen((event) {
      _gyroMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z) * (180 / pi);
      _maybeUpdateSensorUi();
    });
  }

  void _maybeUpdateSensorUi() {
    final now = DateTime.now();
    if (now.difference(_lastSensorUiUpdate) >= _sensorUiInterval) {
      _lastSensorUiUpdate = now;
      if (mounted) setState(() {});
    }
  }

  void _startLocationUpdates() {
    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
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
      _plusCode = S.get('home_awaiting');
    });
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return S.get('home_goodMorning');
    if (hour < 17) return S.get('home_goodAfternoon');
    return S.get('home_goodEvening');
  }

  String _getUserName() {
    final name = MedicalIDService().profile.fullName;
    if (name.isNotEmpty) return name.split(' ').first;
    return AuthService().currentUser?.displayName?.split(' ').first ?? S.get('home_user');
  }

  @override
  Widget build(BuildContext context) {
    final isMonitoring =
        globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;

    return ValueListenableBuilder<String>(
      valueListenable: languageNotifier,
      builder: (context, lang, _) => Scaffold(
      backgroundColor: AppColors.background(context),
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              buildSafePulseSliverAppBar(context),

              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: 16),

                    // Greeting
                    Text(
                      S.get('home_systemOnline'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_getGreeting()}, ${_getUserName()}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary(context),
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
              onLongPress: () {
                globalDetectionEngine.simulateCrashForMlValidation();
              },
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer(context),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.secondaryContainer(context).withValues(alpha: 0.4),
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
    ));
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
            isMonitoring ? S.get('home_protectionActive') : S.get('home_protectionInactive'),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: AppColors.primary(context),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isMonitoring) ...[
                StatusDotLive(color: AppColors.tertiaryFixedDim(context)),
                const SizedBox(width: 8),
                Text(
                  S.get('home_surveillanceLive'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.tertiaryFixedDim(context),
                    letterSpacing: 0.7,
                  ),
                ),
              ] else ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  S.get('home_tapShield'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
            Text(
              S.get('home_liveSensors'),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.onSurface(context),
              ),
            ),
            Text(
              isMonitoring ? (hasAccel ? S.get('home_live') : S.get('home_starting')) : S.get('home_inactive'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
                label: S.get('home_accelerometer'),
                value: hasAccel ? '${_accelMagnitude.toStringAsFixed(2)} G' : '--',
                isLive: hasAccel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSensorTile(
                icon: Icons.explore,
                label: S.get('home_gyroscope'),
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
                label: S.get('home_speed'),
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
                label: S.get('home_gps'),
                value: hasGps ? S.get('home_precise') : (isMonitoring ? S.get('home_acquiring') : S.get('home_offline')),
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
              Icon(icon, color: AppColors.onSurfaceVariant(context), size: 22),
              if (isLive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.tertiaryContainer(context).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tertiaryContainer(context),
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
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: AppColors.primary(context),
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
            label: S.get('home_emergencyContacts'),
            iconBgColor: AppColors.secondaryContainer(context).withValues(alpha: 0.1),
            iconColor: AppColors.secondary(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            icon: Icons.history,
            value: S.get('home_none'),
            label: S.get('home_lastIncident'),
            iconBgColor: AppColors.surfaceContainerHighest(context),
            iconColor: AppColors.onSurfaceVariant(context),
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
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primary(context),
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
            Text(
              S.get('home_recentActivity'),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: AppColors.onSurface(context),
              ),
            ),
            Text(
              S.get('home_viewAll'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
                iconBg: AppColors.surfaceContainerHighest(context),
                iconColor: AppColors.onSurfaceVariant(context),
                title: S.get('home_protectionStarted'),
                subtitle: S.get('home_systemInitialized'),
                showDivider: true,
              ),
              _buildActivityItem(
                icon: Icons.person,
                iconBg: AppColors.surfaceContainerHighest(context),
                iconColor: AppColors.onSurfaceVariant(context),
                title: S.get('home_profileUpdated'),
                subtitle: S.get('home_medicalIdConfigured'),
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
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: AppColors.primary(context),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
                size: 20,
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: AppColors.outlineVariant(context).withValues(alpha: 0.2),
            indent: 70,
          ),
      ],
    );
  }
}
