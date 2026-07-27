import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/language.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/services/auth_service.dart';

class IncidentsScreen extends StatelessWidget {
  const IncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AuthService().uid;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: Text(
          S.get('incidents_title'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: uid == null
          ? Center(
              child: Text(S.get('incidents_signIn'),
                  style: TextStyle(
                      color: AppColors.onSurfaceVariant(context)
                          .withValues(alpha: 0.5))),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('incidents')
                  .where('victimUid', isEqualTo: uid)
                  .orderBy('timestamp', descending: true)
                  .limit(50)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                        color: AppColors.critical(context)),
                  );
                }

                if (snapshot.hasError) {
                  final error = snapshot.error.toString();
                  final needsIndex = error.contains('index') ||
                      error.contains('FAILED_PRECONDITION');
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            needsIndex
                                ? Icons.build_circle_outlined
                                : Icons.error_outline_rounded,
                            size: 48,
                            color: AppColors.warning(context),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            needsIndex
                                ? S.get('incidents_indexRequired')
                                : S.get('incidents_errorLoading'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            needsIndex
                                ? 'A composite index on victimUid + timestamp is needed. Check the Firebase Console to create it.'
                                : error,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.surfaceContainerHigh(context),
                          ),
                          child: Icon(Icons.shield_rounded,
                              size: 40,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.2)),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          S.get('incidents_noIncidents'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onSurfaceVariant(context)
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          S.get('incidents_historyHere'),
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.onSurfaceVariant(context)
                                .withValues(alpha: 0.3),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return SafeArea(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20.0, vertical: 16.0),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final data =
                          docs[index].data() as Map<String, dynamic>;
                      return _buildTimelineItem(context, data, index, docs.length);
                    },
                  ),
                );
              },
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

  Widget _buildTimelineItem(
      BuildContext context, Map<String, dynamic> data, int index, int total) {
    final severity = data['severity'] as String? ?? 'LOW';
    final isCritical = severity == 'CRITICAL' || severity == 'HIGH';
    final status = data['status'] as String? ?? 'ACTIVE';
    final isResolved = status == 'RESOLVED';
    final statusColor =
        isResolved ? AppColors.success(context) : AppColors.warning(context);
    final statusDimColor =
        isResolved ? AppColors.tealDim(context) : AppColors.amberDim(context);
    final lat = data['latitude'] as double? ?? 0.0;
    final lng = data['longitude'] as double? ?? 0.0;
    final confidence = data['confidence'] as double? ?? 0.0;
    final plusCode = data['plusCode'] as String? ?? '';
    final timestamp = data['timestamp'] as Timestamp?;
    final timeStr =
        timestamp != null ? _formatTimestamp(timestamp.toDate()) : S.get('incidents_unknownTime');

    final sevColor = _severityColor(context, severity);
    final sevDimColor = _severityDimColor(context, severity);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sevColor,
                  border: Border.all(
                      color: AppColors.outlineVariant(context), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: sevColor.withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: index == total - 1
                    ? const SizedBox.shrink()
                    : Container(
                        width: 2,
                        color: AppColors.outlineVariant(context)
                            .withValues(alpha: 0.3),
                      ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: GlassCard(
                borderRadius: 20,
                padding: EdgeInsets.zero,
                borderColor: sevColor.withValues(alpha: 0.15),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 3,
                        decoration: BoxDecoration(
                          color: sevColor,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            bottomLeft: Radius.circular(20),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      S.get('incidents_accidentDetected'),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: statusDimColor,
                                      borderRadius:
                                          BorderRadius.circular(8),
                                      border: Border.all(
                                          color: statusColor
                                              .withValues(alpha: 0.3)),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: statusColor,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.onSurfaceVariant(context)
                                      .withValues(alpha: 0.5),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Divider(
                                height: 20,
                                color: AppColors.outlineVariant(context)
                                    .withValues(alpha: 0.2),
                              ),
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 14,
                                      color: AppColors.onSurfaceVariant(context)
                                          .withValues(alpha: 0.5)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      plusCode.isNotEmpty
                                          ? plusCode
                                          : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors
                                              .onSurfaceVariant(context)
                                              .withValues(alpha: 0.7)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(Icons.speed_rounded,
                                      size: 14,
                                      color: AppColors.onSurfaceVariant(context)
                                          .withValues(alpha: 0.5)),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${S.get('incidents_confidence')} ${(confidence * 100).toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.onSurfaceVariant(context)
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius:
                                          BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: confidence,
                                        minHeight: 4,
                                        backgroundColor: AppColors
                                            .surfaceContainerHigh(context),
                                        valueColor:
                                            AlwaysStoppedAnimation(sevColor),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: sevDimColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color:
                                          sevColor.withValues(alpha: 0.25)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isCritical
                                          ? Icons.report_problem_rounded
                                          : Icons.info_rounded,
                                      size: 12,
                                      color: sevColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '$severity ${S.get('incidents_impact')}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: sevColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hour =
        dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} · '
        '${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }
}
