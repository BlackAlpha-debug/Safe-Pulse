import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/services/auth_service.dart';

class IncidentsScreen extends StatelessWidget {
  const IncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AuthService().uid;

    return Scaffold(
      backgroundColor: LifePulseColors.bgDeepDark,
      appBar: AppBar(
        title: const Text('Incident History'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [LifePulseColors.bgDeepDark, Color(0xFF070B16)],
          ),
        ),
        child: uid == null
            ? const Center(
                child: Text('Please sign in to view incidents',
                    style: TextStyle(color: Colors.white54)),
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
                    return const Center(
                      child: CircularProgressIndicator(color: LifePulseColors.critical),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error loading incidents',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                      ),
                    );
                  }

                  final docs = snapshot.data?.docs ?? [];

                  if (docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield_rounded,
                              size: 64, color: Colors.white.withValues(alpha: 0.15)),
                          const SizedBox(height: 16),
                          Text(
                            'No incidents recorded',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your ride history will appear here',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return SafeArea(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final data = docs[index].data() as Map<String, dynamic>;
                        final severity = data['severity'] as String? ?? 'LOW';
                        final isCritical = severity == 'CRITICAL' || severity == 'HIGH';
                        final status = data['status'] as String? ?? 'ACTIVE';
                        final isResolved = status == 'RESOLVED';
                        final statusColor = isResolved ? LifePulseColors.success : LifePulseColors.warning;
                        final lat = data['latitude'] as double? ?? 0.0;
                        final lng = data['longitude'] as double? ?? 0.0;
                        final confidence = data['confidence'] as double? ?? 0.0;
                        final plusCode = data['plusCode'] as String? ?? '';
                        final timestamp = data['timestamp'] as Timestamp?;
                        final timeStr = timestamp != null
                            ? _formatTimestamp(timestamp.toDate())
                            : 'Unknown time';

                        return IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isCritical ? LifePulseColors.critical : LifePulseColors.warning,
                                      border: Border.all(color: Colors.white24, width: 2),
                                    ),
                                  ),
                                  Expanded(
                                    child: index == docs.length - 1
                                        ? const SizedBox.shrink()
                                        : Container(width: 2, color: Colors.white10),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 24.0),
                                  child: GlassCard(
                                    borderRadius: 20,
                                    padding: const EdgeInsets.all(16),
                                    borderColor: Colors.white.withValues(alpha: 0.06),
                                    fillColor: Colors.white.withValues(alpha: 0.02),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Accident Detected',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w900,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: statusColor.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(8),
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
                                            color: Colors.white.withValues(alpha: 0.4),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const Divider(height: 20, color: Colors.white12),
                                        Row(
                                          children: [
                                            const Icon(Icons.location_on_outlined, size: 14, color: Colors.white54),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                plusCode.isNotEmpty
                                                    ? plusCode
                                                    : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                                                style: const TextStyle(fontSize: 12, color: Colors.white70),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            const Icon(Icons.speed_rounded, size: 14, color: Colors.white54),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Confidence: ${(confidence * 100).toStringAsFixed(0)}%',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.white.withValues(alpha: 0.6),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Icon(
                                              isCritical ? Icons.report_problem_rounded : Icons.info,
                                              size: 14,
                                              color: isCritical ? LifePulseColors.critical : LifePulseColors.warning,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '$severity Impact',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: isCritical ? LifePulseColors.critical : LifePulseColors.warning,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} • '
        '${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }
}
