import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/screens/medical_id_screen.dart';
import 'package:roadsos_app/ui/screens/incidents_screen.dart';
import 'package:roadsos_app/ui/screens/emergency_contacts_screen.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/utils/call_utils.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  String _getUserName() {
    final name = MedicalIDService().profile.fullName;
    if (name.isNotEmpty) return name;
    return AuthService().currentUser?.displayName ?? 'User';
  }

  String _getInitials() {
    final name = _getUserName();
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'U';
  }

  @override
  Widget build(BuildContext context) {
    final profile = MedicalIDService().profile;

    return Scaffold(
      backgroundColor: LifePulseColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // App bar
          SliverAppBar(
            floating: true,
            backgroundColor: LifePulseColors.surface.withValues(alpha: 0.8),
            surfaceTintColor: Colors.transparent,
            title: Row(
              children: [
                const Icon(Icons.security, color: LifePulseColors.primary, size: 24),
                const SizedBox(width: 8),
                RichText(
                  text: const TextSpan(children: [
                    TextSpan(
                      text: 'Safe',
                      style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 22, color: LifePulseColors.primary),
                    ),
                    TextSpan(
                      text: 'Pulse',
                      style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 22, color: LifePulseColors.secondaryContainer),
                    ),
                  ]),
                ),
              ],
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: LifePulseColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.sos, color: Colors.white, size: 20),
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(),
                ),
              ),
            ],
          ),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 24),

                // Profile header
                Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: LifePulseColors.primary, width: 2),
                            color: LifePulseColors.surfaceContainerHigh,
                          ),
                          child: Center(
                            child: Text(
                              _getInitials(),
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w700,
                                color: LifePulseColors.primary,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: LifePulseColors.tertiaryContainer,
                              shape: BoxShape.circle,
                              border: Border.all(color: LifePulseColors.background, width: 4),
                            ),
                            child: const Icon(Icons.verified, color: Color(0xFF00752B), size: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _getUserName(),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: LifePulseColors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ADVANCED PROTECTION ENABLED',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: LifePulseColors.onSurfaceVariant,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Emergency Medical Info
                _buildSectionHeader(
                  context,
                  icon: Icons.medical_services,
                  title: 'Emergency Medical Info',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: LifePulseColors.secondaryContainer.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Critical Access',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: LifePulseColors.secondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Blood type card
                GlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(16),
                  borderColor: LifePulseColors.secondaryContainer.withValues(alpha: 0.3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BLOOD TYPE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: LifePulseColors.onSurfaceVariant,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile.bloodGroup.isNotEmpty ? profile.bloodGroup : 'Not Set',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: LifePulseColors.primary,
                            ),
                          ),
                        ],
                      ),
                      Icon(Icons.bloodtype, color: LifePulseColors.secondaryContainer, size: 40),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Allergies + Conditions
                Row(
                  children: [
                    Expanded(
                      child: GlassCard(
                        borderRadius: 16,
                        padding: const EdgeInsets.all(16),
                        borderColor: LifePulseColors.secondaryContainer.withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ALLERGIES',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: LifePulseColors.onSurfaceVariant,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.allergies.isNotEmpty ? profile.allergies : 'None',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: LifePulseColors.primary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                        borderColor: LifePulseColors.secondaryContainer.withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CONDITIONS',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: LifePulseColors.onSurfaceVariant,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.conditions.isNotEmpty ? profile.conditions : 'None',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: LifePulseColors.primary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Emergency Contacts
                _buildSectionHeader(
                  context,
                  icon: Icons.contacts,
                  title: 'Emergency Contacts',
                  trailing: IconButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
                    ),
                    icon: const Icon(Icons.add, color: LifePulseColors.primary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ),
                const SizedBox(height: 12),

                ...profile.contacts.map((contact) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    borderRadius: 16,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: LifePulseColors.surfaceContainerHighest,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              contact.name.isNotEmpty
                                  ? contact.name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: LifePulseColors.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                contact.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: LifePulseColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${contact.relation} -- ${contact.phone}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.7),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => launchCall(contact.phone),
                          icon: const Icon(Icons.call, color: LifePulseColors.tertiaryFixedDim, size: 22),
                        ),
                      ],
                    ),
                  ),
                )),

                if (profile.contacts.isEmpty)
                  GlassCard(
                    borderRadius: 16,
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.person_add, color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.4), size: 32),
                          const SizedBox(height: 8),
                          Text(
                            'No emergency contacts added',
                            style: TextStyle(
                              fontSize: 14,
                              color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 32),

                // Settings
                _buildSectionHeader(
                  context,
                  icon: Icons.settings,
                  title: 'App Settings',
                ),
                const SizedBox(height: 12),
                GlassCard(
                  borderRadius: 16,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _buildSettingsRow(
                        icon: Icons.medical_services,
                        label: 'Edit Medical ID',
                        showDivider: true,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MedicalIDScreen(isReadOnly: false)),
                        ),
                      ),
                      _buildSettingsRow(
                        icon: Icons.history,
                        label: 'Incident History',
                        showDivider: true,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const IncidentsScreen()),
                        ),
                      ),
                      _buildSettingsRow(
                        icon: Icons.notifications_active,
                        label: 'Critical Notifications',
                        showDivider: true,
                      ),
                      _buildSettingsRow(
                        icon: Icons.battery_charging_full,
                        label: 'Battery Optimization',
                        trailing: Text(
                          'Optimized',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: LifePulseColors.tertiaryFixedDim,
                          ),
                        ),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Sign out
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LifePulseColors.secondary,
                      side: BorderSide(
                        color: LifePulseColors.secondaryContainer.withValues(alpha: 0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: () async {
                      await AuthService().signOut();
                    },
                    icon: const Icon(Icons.logout, size: 20),
                    label: const Text(
                      'Sign Out from SafePulse',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'App Version 1.0.0',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: LifePulseColors.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, {
    required IconData icon,
    required String title,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, color: LifePulseColors.onSurfaceVariant, size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: LifePulseColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        ?trailing,
      ],
    );
  }

  Widget _buildSettingsRow({
    required IconData icon,
    required String label,
    required bool showDivider,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: LifePulseColors.onSurfaceVariant, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: LifePulseColors.onSurface,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  trailing,
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.chevron_right,
                  color: LifePulseColors.outlineVariant,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: LifePulseColors.outlineVariant.withValues(alpha: 0.2),
            indent: 52,
          ),
      ],
    );
  }
}
