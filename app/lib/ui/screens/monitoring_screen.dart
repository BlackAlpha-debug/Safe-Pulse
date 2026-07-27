import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:sensors_plus/sensors_plus.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/main.dart';
import 'package:roadsos_app/accident_detection/events/event_dispatcher.dart';
import 'package:roadsos_app/services/plus_code_service.dart';
import 'package:roadsos_app/ui/shared_app_bar.dart';
import 'package:roadsos_app/ui/language.dart';

class MonitoringScreen extends StatefulWidget {
  final bool isActive;
  const MonitoringScreen({super.key, this.isActive = true});

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen>
    with TickerProviderStateMixin {
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<Position>? _positionSub;

  // Live sensor values
  double _accelX = 0, _accelY = 0, _accelZ = 0;
  double _gyroX = 0, _gyroY = 0, _gyroZ = 0;
  double _accelMagnitude = 0;
  double _gyroMagnitude = 0;
  Position? _currentPosition;

  // Bar chart history
  final List<double> _accelHistory = List.generate(20, (_) => 0.0);
  final List<double> _gyroHistory = List.generate(20, (_) => 0.0);

  // Safety score
  int _safetyScore = 94;
  bool _sosTriggered = false;

  // Sensor UI throttle
  DateTime _lastSensorUiUpdate = DateTime.now();
  static const _sensorUiInterval = Duration(milliseconds: 200);

  // Map
  final MapController _mapController = MapController();

  // Animation
  late AnimationController _gaugeController;
  late AnimationController _scanlineController;

  Timer? _updateTimer;
  Timer? _locationRefreshTimer;

  @override
  void initState() {
    super.initState();
    _gaugeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
    _scanlineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _startSensors();
    _startLocation();
    _updateTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) _updateHistory();
    });
  }

  @override
  void didUpdateWidget(covariant MonitoringScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _startSensors();
      _startLocation();
      _scanlineController.repeat();
      _updateTimer ??= Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (mounted) _updateHistory();
      });
    } else if (!widget.isActive && oldWidget.isActive) {
      _accelSub?.cancel();
      _accelSub = null;
      _gyroSub?.cancel();
      _gyroSub = null;
      _positionSub?.cancel();
      _positionSub = null;
      _scanlineController.stop();
      _updateTimer?.cancel();
      _updateTimer = null;
      _locationRefreshTimer?.cancel();
      _locationRefreshTimer = null;
    }
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _positionSub?.cancel();
    _gaugeController.dispose();
    _scanlineController.dispose();
    _updateTimer?.cancel();
    _locationRefreshTimer?.cancel();
    super.dispose();
  }

  void _startSensors() {
    _accelSub = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen((event) {
      _accelX = event.x;
      _accelY = event.y;
      _accelZ = event.z;
      _accelMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
      _maybeUpdateSensorUi();
    });

    _gyroSub = gyroscopeEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen((event) {
      _gyroX = event.x;
      _gyroY = event.y;
      _gyroZ = event.z;
      _gyroMagnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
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

  void _startLocation() async {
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
      _updatePosition(position);
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((position) {
      _updatePosition(position);
    });

    _locationRefreshTimer = Timer.periodic(const Duration(minutes: 2), (_) async {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
        );
        _updatePosition(position);
      } catch (_) {}
    });
  }

  void _updatePosition(Position position) {
    if (!mounted) return;
    setState(() => _currentPosition = position);
    if (position.latitude.isFinite && position.longitude.isFinite) {
      _mapController.move(
        ll.LatLng(position.latitude, position.longitude),
        _mapController.camera.zoom,
      );
    }
  }

  void _updateHistory() {
    setState(() {
      _accelHistory.removeAt(0);
      _accelHistory.add(_accelMagnitude.clamp(0, 20));
      _gyroHistory.removeAt(0);
      _gyroHistory.add(_gyroMagnitude.clamp(0, 10));
      _computeSafetyScore();
    });
  }

  void _computeSafetyScore() {
    final isRunning = globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;
    if (!isRunning) {
      _safetyScore = 94;
      return;
    }
    int score = 100;
    if (_accelMagnitude > 5) {
      score -= 30;
    } else if (_accelMagnitude > 2) score -= 10;
    if (_gyroMagnitude > 3) {
      score -= 25;
    } else if (_gyroMagnitude > 1) score -= 8;
    if (_currentPosition == null) score -= 10;
    _safetyScore = score.clamp(0, 100);

    if (_safetyScore < 30 && !_sosTriggered) {
      _sosTriggered = true;
      globalDetectionEngine.simulateEvent(
        EngineEvent.accidentDetected,
        magnitude: 0.95,
      );
    } else if (_safetyScore >= 30) {
      _sosTriggered = false;
    }
  }

  String _getScoreLabel() {
    if (_safetyScore >= 80) return S.get('mon_optimal');
    if (_safetyScore >= 60) return S.get('mon_moderate');
    if (_safetyScore >= 40) return S.get('mon_elevated');
    return S.get('mon_critical');
  }

  Color _getScoreColor() {
    if (_safetyScore >= 80) return AppColors.tertiaryContainer(context);
    if (_safetyScore >= 60) return AppColors.warning(context);
    return AppColors.secondaryContainer(context);
  }

  @override
  Widget build(BuildContext context) {
    final isMonitoring = globalDetectionEngine.isRunning && !globalDetectionEngine.isPaused;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          buildSafePulseSliverAppBar(context),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 16),

                // Header
                Text(
                  isMonitoring ? S.get('mon_active') : S.get('mon_inactive'),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary(context),
                  ),
                ),
                const SizedBox(height: 8),
                _buildStatusBadges(isMonitoring),

                const SizedBox(height: 24),

                // Safety Score Gauge
                _buildSafetyGauge(isMonitoring),

                const SizedBox(height: 24),

                // Analyzer Status Cards
                _buildAnalyzerCards(isMonitoring),

                const SizedBox(height: 16),

                // Accelerometer Chart
                _buildAccelerometerChart(isMonitoring),

                const SizedBox(height: 16),

                // Gyroscope Chart
                _buildGyroscopeChart(isMonitoring),

                const SizedBox(height: 16),

                // Map Section
                _buildMapSection(),

                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadges(bool isMonitoring) {
    return Wrap(
      spacing: 8,
      children: [
        _buildBadge(Icons.battery_5_bar, '84%'),
        _buildBadge(Icons.signal_cellular_alt, 'LTE'),
        if (isMonitoring)
          _buildBadge(Icons.sensors, S.get('mon_statusActive'), color: AppColors.tertiaryContainer(context)),
      ],
    );
  }

  Widget _buildBadge(IconData icon, String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh(context),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color ?? AppColors.onSurfaceVariant(context)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.onSurfaceVariant(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyGauge(bool isMonitoring) {
    return Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Glow
            if (isMonitoring)
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _getScoreColor().withValues(alpha: 0.08),
                      blurRadius: 60,
                      spreadRadius: 20,
                    ),
                  ],
                ),
              ),

            // Track
            SizedBox(
              width: 200,
              height: 200,
              child: CustomPaint(
                painter: _GaugePainter(
                  progress: isMonitoring ? _safetyScore / 100.0 : 0.0,
                  trackColor: AppColors.outlineVariant(context).withValues(alpha: 0.3),
                  progressColor: _getScoreColor(),
                ),
              ),
            ),

            // Center text
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  S.get('mon_safetyScore'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedBuilder(
                  animation: _gaugeController,
                  builder: (_, _) => Text(
                    isMonitoring ? '$_safetyScore' : '--',
                    style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary(context),
                      height: 1.0,
                      letterSpacing: -2,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isMonitoring ? _getScoreLabel() : S.get('mon_scoreInactive'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isMonitoring ? _getScoreColor() : AppColors.onSurfaceVariant(context),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyzerCards(bool isMonitoring) {
    return Row(
      children: [
        Expanded(
          child: GlassCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.get('mon_motionAnalyzer'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      isMonitoring ? Icons.check_circle : Icons.pause_circle_outline,
                      color: isMonitoring ? AppColors.tertiaryContainer(context) : AppColors.onSurfaceVariant(context),
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isMonitoring ? S.get('mon_normal') : S.get('mon_idle'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GlassCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                if (isMonitoring)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedBuilder(
                        animation: _scanlineController,
                        builder: (_, _) => Align(
                          alignment: Alignment(0, -1 + 2 * _scanlineController.value),
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withValues(alpha: 0.08),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.get('mon_orientation'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          isMonitoring ? Icons.sync : Icons.sync_disabled,
                          color: isMonitoring ? AppColors.primary(context) : AppColors.onSurfaceVariant(context),
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isMonitoring ? S.get('mon_analyzing') : S.get('mon_idle'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccelerometerChart(bool isMonitoring) {
    return GlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                S.get('mon_accelXYZ'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary(context),
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                isMonitoring ? '${_accelMagnitude.toStringAsFixed(2)} G' : '--',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (isMonitoring)
            Row(
              children: [
                _buildAxisLabel('X', _accelX),
                const SizedBox(width: 12),
                _buildAxisLabel('Y', _accelY),
                const SizedBox(width: 12),
                _buildAxisLabel('Z', _accelZ),
              ],
            ),
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: CustomPaint(
              size: const Size(double.infinity, 96),
              painter: _BarChartPainter(
                values: _accelHistory,
                maxValue: 20,
                barColor: AppColors.primary(context),
                accentColor: AppColors.tertiaryContainer(context),
                isActive: isMonitoring,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGyroscopeChart(bool isMonitoring) {
    return GlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                S.get('mon_gyroscope'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary(context),
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                isMonitoring ? '${_gyroMagnitude.toStringAsFixed(1)} d/s' : '--',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildGyroBar('X', _gyroX, 10, isMonitoring)),
              const SizedBox(width: 12),
              Expanded(child: _buildGyroBar('Y', _gyroY, 10, isMonitoring)),
              const SizedBox(width: 12),
              Expanded(child: _buildGyroBar('Z', _gyroZ, 10, isMonitoring)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGyroBar(String axis, double value, double max, bool isActive) {
    final fraction = isActive ? (value.abs() / max).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          axis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 4,
            backgroundColor: AppColors.surfaceContainerHighest(context),
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary(context)),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isActive ? value.toStringAsFixed(2) : '--',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }

  Widget _buildAxisLabel(String axis, double value) {
    return Text(
      '$axis: ${value.toStringAsFixed(2)}',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildMapSection() {
    final lat = _currentPosition?.latitude;
    final lng = _currentPosition?.longitude;
    final hasValidCoords = lat != null && lng != null && lat.isFinite && lng.isFinite;
    final plusCode = hasValidCoords ? PlusCodeService.encode(lat, lng) : null;
    final center = hasValidCoords
        ? ll.LatLng(lat, lng)
        : const ll.LatLng(0, 0);

    return GlassCard(
      borderRadius: 16,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: hasValidCoords
                  ? FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom: 16,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                        ),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.roadsos_app',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: center,
                              width: 40,
                              height: 40,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: AppColors.secondaryContainer(context),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Container(
                      color: AppColors.surfaceContainer(context),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_searching, color: AppColors.onSurfaceVariant(context), size: 32),
                            const SizedBox(height: 8),
                            Text(
                              S.get('mon_acquiringGps'),
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.onSurfaceVariant(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.get('mon_currentLocation'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        plusCode ?? S.get('mon_awaitingGps'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasValidCoords)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh(context),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      '${lat.toStringAsFixed(4)}°${lat >= 0 ? 'N' : 'S'}, ${lng.toStringAsFixed(4)}°${lng >= 0 ? 'E' : 'W'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary(context),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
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

class _GaugePainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  _GaugePainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;
    const strokeWidth = 8.0;
    const startAngle = 2.3; // ~132 degrees
    const sweepAngle = 4.6; // ~263 degrees

    // Track
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = trackColor
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Progress
    if (progress > 0) {
      final progressSweep = sweepAngle * progress;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepAngle,
        colors: [Colors.white, progressColor],
      ).createShader(rect);

      canvas.drawArc(
        rect,
        startAngle,
        progressSweep,
        false,
        Paint()
          ..shader = shader
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.progress != progress || old.progressColor != progressColor;
}

class _BarChartPainter extends CustomPainter {
  final List<double> values;
  final double maxValue;
  final Color barColor;
  final Color accentColor;
  final bool isActive;

  _BarChartPainter({
    required this.values,
    required this.maxValue,
    required this.barColor,
    required this.accentColor,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final barWidth = (size.width - (values.length - 1) * 3) / values.length;

    for (int i = 0; i < values.length; i++) {
      final normalized = isActive ? (values[i] / maxValue).clamp(0.0, 1.0) : 0.05;
      final barHeight = max(2.0, normalized * size.height);
      final x = i * (barWidth + 3);
      final y = size.height - barHeight;

      final opacity = isActive ? (0.2 + normalized * 0.8) : 0.1;
      final isHighValue = normalized > 0.7;
      final color = isHighValue ? accentColor : barColor;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, Paint()..color = color.withValues(alpha: opacity));
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter old) =>
      values != old.values || isActive != old.isActive;
}

