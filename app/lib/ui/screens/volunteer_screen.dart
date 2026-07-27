import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/helper_network/location_index_service.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/ui/shared_app_bar.dart';
import 'package:roadsos_app/ui/language.dart';

class VolunteerScreen extends StatefulWidget {
  const VolunteerScreen({super.key});

  @override
  State<VolunteerScreen> createState() => _VolunteerScreenState();
}

class _VolunteerScreenState extends State<VolunteerScreen>
    with TickerProviderStateMixin {
  bool _isAvailable = false;
  bool _updatingPresence = false;
  bool _hasActiveMission = false;
  String _missionStatus = 'ASSIGNED';

  bool _howItWorksExpanded = false;
  bool _historyExpanded = true;

  double _rating = 0.0;
  int _livesAssisted = 0;
  final int _nearbyHelpers = 0;
  int _totalDispatches = 0;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _loadHelperMetrics();
  }

  Future<void> _loadHelperMetrics() async {
    final uid = AuthService().uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('helpers')
          .doc(uid)
          .get();
      if (doc.exists && mounted) {
        final data = doc.data()!;
        setState(() {
          _rating = (data['reputationScore'] as num?)?.toDouble() ?? 0.0;
          _livesAssisted = (data['livesAssisted'] as num?)?.toInt() ?? 0;
          _totalDispatches = (data['totalDispatches'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (e) {
      debugPrint('[Volunteer] Failed to load metrics: $e');
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _toggleAvailability(bool val) async {
    setState(() => _updatingPresence = true);

    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
    } catch (_) {
      position = Position(
        latitude: 13.0722,
        longitude: 80.1901,
        timestamp: DateTime.now(),
        accuracy: 10,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }

    await LocationIndexService().updatePresence(
      AuthService().uid ?? '',
      position.latitude,
      position.longitude,
      val ? 'ONLINE' : 'OFFLINE',
    );

    if (mounted) {
      setState(() {
        _isAvailable = val;
        _updatingPresence = false;
        if (_isAvailable) {
          _pulseController.repeat();
        } else {
          _pulseController.stop();
          _pulseController.reset();
          _hasActiveMission = false;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isAvailable
              ? S.get('vol_networkActive')
              : S.get('vol_offDuty')),
          backgroundColor: _isAvailable
              ? AppColors.tertiaryContainer(context).withValues(alpha: 0.85)
              : AppColors.surfaceContainerHigh(context),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          buildSafePulseSliverAppBar(context),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeroStatusCard(),
                const SizedBox(height: 20),

                if (_hasActiveMission) ...[
                  _buildActiveMission(),
                  const SizedBox(height: 20),
                ],

                _buildStatsRow(),
                const SizedBox(height: 20),

                _buildHowItWorks(),
                const SizedBox(height: 20),

                _buildRecentActivity(),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStatusCard() {
    final color = _isAvailable
        ? AppColors.tertiaryContainer(context)
        : AppColors.onSurfaceVariant(context);

    return GlassCard(
      borderRadius: 20,
      borderColor: color.withValues(alpha: _isAvailable ? 0.3 : 0.1),
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_isAvailable)
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (_, _) => Opacity(
                          opacity: (1.0 - _pulseController.value) * 0.4,
                          child: Transform.scale(
                            scale: 1.0 + _pulseController.value * 0.5,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: color, width: 1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withValues(alpha: 0.15),
                        border: Border.all(color: color.withValues(alpha: 0.4)),
                      ),
                      child: Icon(
                        _isAvailable ? Icons.verified_user : Icons.shield_outlined,
                        color: color,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: color.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6, height: 6,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isAvailable ? S.get('vol_online') : S.get('vol_offline'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: color,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isAvailable ? S.get('vol_availableToHelp') : S.get('vol_offDutyStatus'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isAvailable
                          ? S.get('vol_monitoringAlerts')
                          : S.get('vol_enableToJoin'),
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: AppColors.outlineVariant(context).withValues(alpha: 0.15)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.get('vol_responderStatus'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isAvailable
                          ? S.get('vol_receiveAlerts')
                          : S.get('vol_toggleDispatches'),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              _updatingPresence
                  ? SizedBox(
                      width: 24, height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
                    )
                  : Switch.adaptive(
                      value: _isAvailable,
                      activeColor: AppColors.tertiaryContainer(context),
                      activeTrackColor: AppColors.tertiaryContainer(context).withValues(alpha: 0.3),
                      onChanged: (val) => _toggleAvailability(val),
                    ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            S.get('vol_yourImpact'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
              letterSpacing: 1.5,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: _buildStatCard(S.get('vol_livesAssisted'), '$_livesAssisted', Icons.favorite, AppColors.secondaryContainer(context))),
            const SizedBox(width: 10),
            Expanded(child: _buildStatCard(S.get('vol_responseRating'), '$_rating', Icons.star, AppColors.warning(context))),
            const SizedBox(width: 10),
            Expanded(child: _buildStatCard(S.get('vol_totalDispatches'), '$_totalDispatches', Icons.bolt, AppColors.volunteerPurple(context))),
          ],
        ),
        const SizedBox(height: 10),
        GlassCard(
          borderRadius: 16,
          borderColor: AppColors.tertiaryContainer(context).withValues(alpha: 0.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.tertiaryContainer(context).withValues(alpha: 0.15),
                ),
                child: Icon(Icons.people_alt, color: AppColors.tertiaryContainer(context), size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.get('vol_helpersOnline'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tertiaryContainer(context).withValues(alpha: 0.7),
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_nearbyHelpers ${S.get('vol_respondersActive')}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.tertiaryContainer(context).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_nearbyHelpers',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tertiaryContainer(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return GlassCard(
      borderRadius: 16,
      borderColor: color.withValues(alpha: 0.15),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.primary(context),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorks() {
    final steps = [
      (S.get('vol_goOnline'), S.get('vol_enableResponder'), Icons.toggle_on, AppColors.tertiaryFixedDim(context)),
      (S.get('vol_receiveAlert'), S.get('vol_getCrashLocation'), Icons.notifications_active, AppColors.warning(context)),
      (S.get('vol_navigateHelp'), S.get('vol_arriveAssist'), Icons.navigation, AppColors.volunteerPurple(context)),
    ];

    return GlassCard(
      borderRadius: 20,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _howItWorksExpanded = !_howItWorksExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5)),
                  const SizedBox(width: 8),
                  Text(
                    S.get('vol_howItWorks'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                      letterSpacing: 1.5,
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _howItWorksExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(Icons.keyboard_arrow_down, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5), size: 20),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Column(
                children: [
                  Divider(height: 1, color: AppColors.outlineVariant(context).withValues(alpha: 0.2)),
                  const SizedBox(height: 14),
                  ...steps.asMap().entries.map((entry) {
                    final i = entry.key;
                    final (title, subtitle, icon, color) = entry.value;
                    return Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40, height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(alpha: 0.12),
                                border: Border.all(color: color.withValues(alpha: 0.3)),
                              ),
                              child: Icon(icon, color: color, size: 18),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary(context))),
                                  Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5))),
                                ],
                              ),
                            ),
                            Container(
                              width: 22, height: 22,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.15)),
                              child: Center(
                                child: Text('${i + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
                              ),
                            ),
                          ],
                        ),
                        if (i < steps.length - 1)
                          Padding(
                            padding: const EdgeInsets.only(left: 20, top: 6, bottom: 6),
                            child: Container(width: 1, height: 16, color: AppColors.outlineVariant(context).withValues(alpha: 0.2)),
                          ),
                      ],
                    );
                  }),
                ],
              ),
            ),
            crossFadeState: _howItWorksExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 300),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    return StreamBuilder<QuerySnapshot>(
      stream: AuthService().uid != null
          ? FirebaseFirestore.instance
              .collection('incidents')
              .where('victimUid', isEqualTo: AuthService().uid)
              .orderBy('timestamp', descending: true)
              .limit(10)
              .snapshots()
          : const Stream.empty(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        return GlassCard(
          borderRadius: 20,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _historyExpanded = !_historyExpanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.history, size: 16, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5)),
                      const SizedBox(width: 8),
                      Text(
                        S.get('vol_incidentHistory'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer(context).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${docs.length}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.secondaryContainer(context)),
                        ),
                      ),
                      const Spacer(),
                      AnimatedRotation(
                        turns: _historyExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(Icons.keyboard_arrow_down, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5), size: 20),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity),
                secondChild: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    children: [
                      Divider(height: 1, color: AppColors.outlineVariant(context).withValues(alpha: 0.2)),
                      const SizedBox(height: 12),
                      if (docs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            S.get('vol_noIncidents'),
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                            ),
                          ),
                        )
                      else
                        ...docs.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          final severity = data['severity'] as String? ?? 'LOW';
                          final status = data['status'] as String? ?? 'ACTIVE';
                          final isCritical = severity == 'CRITICAL' || severity == 'HIGH';
                          final dotColor = isCritical ? AppColors.secondaryContainer(context) : AppColors.warning(context);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: AppColors.surfaceContainer(context),
                                border: Border.all(color: dotColor.withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10, height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: dotColor,
                                      boxShadow: [BoxShadow(color: dotColor.withValues(alpha: 0.5), blurRadius: 6)],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(S.get('vol_accidentDetected'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary(context))),
                                        const SizedBox(height: 2),
                                        Text('$severity ${S.get('vol_impact')}', style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5))),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: dotColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: dotColor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                crossFadeState: _historyExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 350),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActiveMission() {
    return GlassCard(
      borderRadius: 20,
      borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.4),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusDotLive(color: AppColors.secondaryContainer(context)),
              const SizedBox(width: 8),
              Text(
                '${S.get('vol_activeDispatch')}  --  $_missionStatus',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.secondaryContainer(context),
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _hasActiveMission = false),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.06),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5), size: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const LiveMapPreview(height: 180, showDirections: true),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.onSurface(context),
                    side: BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => setState(() => _missionStatus = 'ON_SCENE'),
                  child: Text(S.get('vol_markOnScene'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.tertiaryContainer(context),
                    foregroundColor: const Color(0xFF002107),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    setState(() => _hasActiveMission = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(S.get('vol_missionCompleted')),
                        backgroundColor: AppColors.tertiaryContainer(context),
                      ),
                    );
                  },
                  child: Text(S.get('vol_complete'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final bool isOnline;
  const _StatusBadge({required this.isOnline});

  @override
  Widget build(BuildContext context) {
    final color = isOnline ? AppColors.tertiaryContainer(context) : AppColors.onSurfaceVariant(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        isOnline ? 'LIVE' : 'OFF',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
