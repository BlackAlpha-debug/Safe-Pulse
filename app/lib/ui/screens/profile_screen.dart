import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/screens/medical_id_screen.dart';
import 'package:roadsos_app/ui/screens/incidents_screen.dart';
import 'package:roadsos_app/ui/screens/emergency_contacts_screen.dart';
import 'package:roadsos_app/services/auth_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/utils/call_utils.dart';
import 'package:roadsos_app/ui/shared_app_bar.dart';
import 'package:roadsos_app/ui/language.dart';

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

    return ValueListenableBuilder<String>(
      valueListenable: languageNotifier,
      builder: (context, lang, _) => Scaffold(
      backgroundColor: AppColors.background(context),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          buildSafePulseSliverAppBar(context),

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
                            border: Border.all(color: AppColors.primary(context), width: 2),
                            color: AppColors.surfaceContainerHigh(context),
                          ),
                          child: Center(
                            child: Text(
                              _getInitials(),
                              style: TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary(context),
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
                              color: AppColors.tertiaryContainer(context),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.background(context), width: 4),
                            ),
                            child: const Icon(Icons.verified, color: Color(0xFF00752B), size: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _getUserName(),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      S.get('profile_advancedProtection'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onSurfaceVariant(context),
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
                  title: S.get('profile_emergencyMedicalInfo'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryContainer(context).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      S.get('profile_criticalAccess'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondary(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Blood type card
                GlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(16),
                  borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.get('profile_bloodType'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onSurfaceVariant(context),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile.bloodGroup.isNotEmpty ? profile.bloodGroup : S.get('profile_notSet'),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary(context),
                            ),
                          ),
                        ],
                      ),
                      Icon(Icons.bloodtype, color: AppColors.secondaryContainer(context), size: 40),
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
                        borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.get('profile_allergies'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurfaceVariant(context),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.allergies.isNotEmpty ? profile.allergies : S.get('profile_none'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primary(context),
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
                        borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.get('profile_conditions'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurfaceVariant(context),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.conditions.isNotEmpty ? profile.conditions : S.get('profile_none'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primary(context),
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

                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: GlassCard(
                        borderRadius: 16,
                        padding: const EdgeInsets.all(16),
                        borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.get('profile_helpline'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurfaceVariant(context),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.effectiveHelpline,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primary(context),
                              ),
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
                        borderColor: AppColors.secondaryContainer(context).withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.get('profile_vehicle'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurfaceVariant(context),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              profile.vehicleInfo.isNotEmpty ? profile.vehicleInfo : S.get('profile_notSet'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primary(context),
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
                  title: S.get('profile_emergencyContacts'),
                  trailing: IconButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
                    ),
                    icon: Icon(Icons.add, color: AppColors.primary(context)),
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
                            color: AppColors.surfaceContainerHighest(context),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              contact.name.isNotEmpty
                                  ? contact.name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary(context),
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
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary(context),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${contact.relation} -- ${contact.phone}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.7),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => launchCall(contact.phone),
                          icon: Icon(Icons.call, color: AppColors.tertiaryFixedDim(context), size: 22),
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
                          Icon(Icons.person_add, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4), size: 32),
                          const SizedBox(height: 8),
                          Text(
                            S.get('profile_noContacts'),
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.6),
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
                  title: S.get('profile_appSettings'),
                ),
                const SizedBox(height: 12),
                GlassCard(
                  borderRadius: 16,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _buildSettingsRow(
                        context,
                        icon: Icons.medical_services,
                        label: S.get('profile_editMedicalId'),
                        showDivider: true,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MedicalIDScreen(isReadOnly: false)),
                        ),
                      ),
                      _buildSettingsRow(
                        context,
                        icon: Icons.history,
                        label: S.get('profile_incidentHistory'),
                        showDivider: true,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const IncidentsScreen()),
                        ),
                      ),
                      _buildSettingsRow(
                        context,
                        icon: Icons.language,
                        label: S.get('profile_language'),
                        showDivider: false,
                        trailing: Text(
                          languageNotifier.value == 'ur' ? 'اردو' : 'English',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.onSurfaceVariant(context),
                          ),
                        ),
                        onTap: () {
                          final newLang = languageNotifier.value == 'en' ? 'ur' : 'en';
                          languageNotifier.value = newLang;
                          final updatedProfile = MedicalIDService().profile.copyWith(language: newLang);
                          MedicalIDService().updateProfile(updatedProfile);
                        },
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
                      foregroundColor: AppColors.secondary(context),
                      side: BorderSide(
                        color: AppColors.secondaryContainer(context).withValues(alpha: 0.5),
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
                    label: Text(
                      S.get('profile_signOut'),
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
                    S.get('profile_appVersion'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
                    ),
                  ),
                ),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildSectionHeader(BuildContext context, {
    required IconData icon,
    required String title,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppColors.onSurfaceVariant(context), size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: AppColors.primary(context),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ?trailing,
      ],
    );
  }

  Widget _buildSettingsRow(
    BuildContext context, {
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
                Icon(icon, color: AppColors.onSurfaceVariant(context), size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: AppColors.onSurface(context),
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  trailing,
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.chevron_right,
                  color: AppColors.outlineVariant(context),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: AppColors.outlineVariant(context).withValues(alpha: 0.2),
            indent: 52,
          ),
      ],
    );
  }
}
