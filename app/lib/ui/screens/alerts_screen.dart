import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/ui/shared_app_bar.dart';
import 'package:roadsos_app/ui/language.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [buildSafePulseSliverAppBar(context)],
        body: _buildAlertsList(context),
      ),
    );
  }

  Widget _buildAlertsList(BuildContext context) {
    final uid = AuthService().uid;
    if (uid == null) return _buildEmptyState(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('incidents')
          .where('victimUid', isEqualTo: uid)
          .orderBy('timestamp', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: AppColors.secondaryContainer(context),
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildEmptyState(context);
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return _buildEmptyState(context);

        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            return _buildAlertCard(context, data);
          },
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceContainerHigh(context),
            ),
            child: Icon(
              Icons.notifications_none_rounded,
              size: 40,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.3),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            S.get('alerts_noAlerts'),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.primary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            S.get('alerts_whenDetected'),
            style: TextStyle(
              fontSize: 14,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Color _severityColor(BuildContext context, String severity) {
    switch (severity) {
      case 'CRITICAL':
      case 'HIGH':
        return AppColors.critical(context);
      case 'MEDIUM':
        return AppColors.warning(context);
      default:
        return AppColors.success(context);
    }
  }

  Color _severityDimColor(BuildContext context, String severity) {
    switch (severity) {
      case 'CRITICAL':
      case 'HIGH':
        return AppColors.redDim(context);
      case 'MEDIUM':
        return AppColors.amberDim(context);
      default:
        return AppColors.tealDim(context);
    }
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'RESOLVED':
        return AppColors.success(context);
      case 'CRITICAL':
        return AppColors.critical(context);
      default:
        return AppColors.warning(context);
    }
  }

  Color _statusDimColor(BuildContext context, String status) {
    switch (status) {
      case 'RESOLVED':
        return AppColors.tealDim(context);
      case 'CRITICAL':
        return AppColors.redDim(context);
      default:
        return AppColors.amberDim(context);
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}${S.get('alerts_moAgo')}';
    if (diff.inDays > 0) return '${diff.inDays}${S.get('alerts_dAgo')}';
    if (diff.inHours > 0) return '${diff.inHours}${S.get('alerts_hAgo')}';
    if (diff.inMinutes > 0) return '${diff.inMinutes}${S.get('alerts_mAgo')}';
    return S.get('alerts_justNow');
  }

  Widget _buildAlertCard(BuildContext context, Map<String, dynamic> data) {
    final severity = data['severity'] as String? ?? 'LOW';
    final status = data['status'] as String? ?? 'ACTIVE';
    final lat = data['latitude'] as double? ?? 0.0;
    final lng = data['longitude'] as double? ?? 0.0;
    final confidence = data['confidence'] as double? ?? 0.0;
    final plusCode = data['plusCode'] as String? ?? '';
    final timestamp = data['timestamp'] as Timestamp?;

    final sevColor = _severityColor(context, severity);
    final sevDimColor = _severityDimColor(context, severity);
    final statColor = _statusColor(context, status);
    final statDimColor = _statusDimColor(context, status);

    String timeStr = '';
    String agoStr = '';
    if (timestamp != null) {
      final dt = timestamp.toDate();
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      timeStr =
          '${months[dt.month - 1]} ${dt.day}, ${dt.year} · $hour:${dt.minute.toString().padLeft(2, '0')} $ampm';
      agoStr = _timeAgo(dt);
    }

    final locationStr = plusCode.isNotEmpty
        ? plusCode
        : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';

    return GlassCard(
      borderRadius: 16,
      borderColor: sevColor.withValues(alpha: 0.15),
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: sevColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: sevDimColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: sevColor.withValues(alpha: 0.3)),
                          ),
                          child: Icon(
                            severity == 'CRITICAL' || severity == 'HIGH'
                                ? Icons.warning_rounded
                                : severity == 'MEDIUM'
                                    ? Icons.error_outline_rounded
                                    : Icons.info_outline_rounded,
                            color: sevColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                S.get('alerts_accidentDetected'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary(context),
                                ),
                              ),
                              if (timeStr.isNotEmpty)
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.onSurfaceVariant(context)
                                              .withValues(alpha: 0.5),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (agoStr.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        agoStr,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.onSurfaceVariant(context)
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statDimColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: statColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: statColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(
                        height: 1,
                        color:
                            AppColors.outlineVariant(context).withValues(alpha: 0.2)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.onSurfaceVariant(context)
                                .withValues(alpha: 0.5)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            locationStr,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.7),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: sevDimColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: sevColor.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            severity,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sevColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (confidence > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(Icons.speed_rounded,
                              size: 14,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.5)),
                          const SizedBox(width: 6),
                          Text(
                            '${S.get('alerts_confidence')} ${(confidence * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: confidence,
                                minHeight: 4,
                                backgroundColor: AppColors.surfaceContainerHigh(context),
                                valueColor: AlwaysStoppedAnimation(sevColor),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
