import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/services/auth_service.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LifePulseColors.background,
      appBar: AppBar(
        title: const Text('Alerts'),
        centerTitle: true,
        backgroundColor: LifePulseColors.surface.withValues(alpha: 0.8),
      ),
      body: _buildAlertsList(),
    );
  }

  Widget _buildAlertsList() {
    final uid = AuthService().uid;
    if (uid == null) {
      return _buildEmptyState();
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('incidents')
          .where('victimUid', isEqualTo: uid)
          .orderBy('timestamp', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: LifePulseColors.secondaryContainer,
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            return _buildAlertCard(data);
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none,
            size: 64,
            color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          const Text(
            'No alerts yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: LifePulseColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'When incidents are detected, they will appear here',
            style: TextStyle(
              fontSize: 14,
              color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertCard(Map<String, dynamic> data) {
    final severity = data['severity'] as String? ?? 'LOW';
    final status = data['status'] as String? ?? 'ACTIVE';
    final lat = data['latitude'] as double? ?? 0.0;
    final lng = data['longitude'] as double? ?? 0.0;
    final timestamp = data['timestamp'] as Timestamp?;
    final isCritical = severity == 'CRITICAL' || severity == 'HIGH';
    final dotColor = isCritical ? LifePulseColors.secondaryContainer : LifePulseColors.warning;

    String timeStr = '';
    if (timestamp != null) {
      final dt = timestamp.toDate();
      const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      timeStr = '${months[dt.month - 1]} ${dt.day}, ${dt.year} -- $hour:${dt.minute.toString().padLeft(2, '0')} $ampm';
    }

    return GlassCard(
      borderRadius: 16,
      borderColor: dotColor.withValues(alpha: 0.2),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: dotColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCritical ? Icons.warning : Icons.info_outline,
                  color: dotColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Accident Detected',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: LifePulseColors.primary,
                      ),
                    ),
                    if (timeStr.isNotEmpty)
                      Text(
                        timeStr,
                        style: TextStyle(
                          fontSize: 12,
                          color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: dotColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: dotColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: LifePulseColors.outlineVariant.withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 14, color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.5)),
              const SizedBox(width: 6),
              Text(
                '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                style: TextStyle(
                  fontSize: 13,
                  color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: dotColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  severity,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: dotColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
