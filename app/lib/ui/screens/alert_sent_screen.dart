import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/language.dart';
import 'package:roadsos_app/main.dart';

class AlertSentScreen extends StatelessWidget {
  const AlertSentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.primary(context), size: 20),
          onPressed: () {
            globalEmergencyService.cancelEmergency();
          },
        ),
        title: Text(S.get('alertSent_title')),
        centerTitle: true,
        backgroundColor: AppColors.surface(context).withValues(alpha: 0.8),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 10),

            // Success icon
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.tertiaryContainer(context),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.tertiaryContainer(context).withValues(alpha: 0.3),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(Icons.check, color: Color(0xFF002107), size: 32),
            ),
            const SizedBox(height: 20),
            Text(
              S.get('alertSent_helpOnWay'),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: AppColors.tertiaryContainer(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              S.get('alertSent_locationShared'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 28),

            // Status card
            GlassCard(
              borderRadius: 16,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _buildStatusRow(context, Icons.people_outline, S.get('alertSent_emergencyContacts'), S.get('alertSent_notified3')),
                  Divider(height: 1, color: AppColors.outlineVariant(context).withValues(alpha: 0.2), indent: 56),
                  _buildStatusRow(context, Icons.volunteer_activism_outlined, S.get('alertSent_nearbyHelpers'), S.get('alertSent_notified12')),
                  Divider(height: 1, color: AppColors.outlineVariant(context).withValues(alpha: 0.2), indent: 56),
                  _buildStatusRow(context, Icons.location_on_outlined, S.get('alertSent_liveLocation'), S.get('alertSent_sharingActive')),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const LiveMapPreview(height: 180, showDirections: false),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryContainer(context).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(Icons.share_location, color: AppColors.tertiaryContainer(context), size: 14),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      S.get('alertSent_sharingLive'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary(context),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    StatusDotLive(color: AppColors.tertiaryContainer(context), size: 6),
                    const SizedBox(width: 4),
                    Text(
                      S.get('alertSent_live'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tertiaryContainer(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.surfaceContainerHigh(context),
                  foregroundColor: AppColors.primary(context),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(S.get('alertSent_linkShared')),
                      backgroundColor: AppColors.tertiaryContainer(context),
                    ),
                  );
                },
                icon: const Icon(Icons.ios_share, size: 18),
                label: Text(
                  S.get('alertSent_shareLocation'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(BuildContext context, IconData icon, String title, String status) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerHigh(context),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: AppColors.onSurfaceVariant(context), size: 18),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.primary(context),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            status,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.check_circle, color: AppColors.tertiaryContainer(context), size: 16),
        ],
      ),
    );
  }
}
