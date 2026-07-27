import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/language.dart';
import 'package:roadsos_app/ui/components/qr_code_painter.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/ui/app_shell.dart';
import 'package:roadsos_app/ui/screens/emergency_contacts_screen.dart';

class MedicalIDScreen extends StatefulWidget {
  final bool isReadOnly;
  final bool isFirstSetup;

  const MedicalIDScreen({
    super.key,
    this.isReadOnly = false,
    this.isFirstSetup = false,
  });

  @override
  State<MedicalIDScreen> createState() => _MedicalIDScreenState();
}

class _MedicalIDScreenState extends State<MedicalIDScreen>
    with SingleTickerProviderStateMixin {
  final _service = MedicalIDService();
  late bool _isEditing;
  bool _qrExpanded = true;

  late AnimationController _animController;
  late Animation<double> _fadeIn;

  // Form key and controllers
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _genderController;
  late TextEditingController _bloodController;
  late TextEditingController _conditionsController;
  late TextEditingController _allergiesController;
  late TextEditingController _medicationsController;
  late TextEditingController _addressController;
  late TextEditingController _hospitalController;
  late TextEditingController _vehicleInfoController;
  late TextEditingController _helplineController;
  late String _selectedRegion;

  // Contact controllers only used during first-setup flow
  TextEditingController? _c1NameController;
  TextEditingController? _c1RelationController;
  TextEditingController? _c1PhoneController;
  TextEditingController? _c2NameController;
  TextEditingController? _c2RelationController;
  TextEditingController? _c2PhoneController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _isEditing = widget.isFirstSetup;
    _initControllers();
  }

  @override
  void dispose() {
    _animController.dispose();
    _disposeControllers();
    super.dispose();
  }

  void _initControllers() {
    final p = _service.profile;
    _nameController = TextEditingController(text: p.fullName);
    _ageController = TextEditingController(text: p.age.toString());
    _genderController = TextEditingController(text: p.gender);
    _bloodController = TextEditingController(text: p.bloodGroup);
    _conditionsController = TextEditingController(text: p.conditions);
    _allergiesController = TextEditingController(text: p.allergies);
    _medicationsController = TextEditingController(text: p.medications);
    _addressController = TextEditingController(text: p.address);
    _hospitalController = TextEditingController(text: p.preferredHospital);
    _vehicleInfoController = TextEditingController(text: p.vehicleInfo);
    _helplineController = TextEditingController(text: p.helplineNumber);
    _selectedRegion = p.region;

    if (widget.isFirstSetup) {
      final c1 = p.contacts.isNotEmpty
          ? p.contacts[0]
          : EmergencyContact(name: '', relation: '', phone: '');
      final c2 = p.contacts.length > 1
          ? p.contacts[1]
          : EmergencyContact(name: '', relation: '', phone: '');

      _c1NameController = TextEditingController(text: c1.name);
      _c1RelationController = TextEditingController(text: c1.relation);
      _c1PhoneController = TextEditingController(text: c1.phone);
      _c2NameController = TextEditingController(text: c2.name);
      _c2RelationController = TextEditingController(text: c2.relation);
      _c2PhoneController = TextEditingController(text: c2.phone);
    }
  }

  void _disposeControllers() {
    for (final c in [
      _nameController, _ageController, _genderController, _bloodController,
      _conditionsController, _allergiesController, _medicationsController,
      _addressController, _hospitalController, _vehicleInfoController,
      _helplineController,
    ]) {
      c.dispose();
    }
    _c1NameController?.dispose();
    _c1RelationController?.dispose();
    _c1PhoneController?.dispose();
    _c2NameController?.dispose();
    _c2RelationController?.dispose();
    _c2PhoneController?.dispose();
  }

  void _saveForm() {
    if (_formKey.currentState!.validate()) {
      final contacts = widget.isFirstSetup
          ? [
              EmergencyContact(
                name: _c1NameController!.text.trim(),
                relation: _c1RelationController!.text.trim(),
                phone: _c1PhoneController!.text.trim(),
              ),
              EmergencyContact(
                name: _c2NameController!.text.trim(),
                relation: _c2RelationController!.text.trim(),
                phone: _c2PhoneController!.text.trim(),
              ),
            ]
          : _service.profile.contacts;

      final updated = MedicalIDModel(
        fullName: _nameController.text.trim(),
        age: int.tryParse(_ageController.text.trim()) ?? 24,
        gender: _genderController.text.trim(),
        bloodGroup: _bloodController.text.trim(),
        conditions: _conditionsController.text.trim(),
        allergies: _allergiesController.text.trim(),
        medications: _medicationsController.text.trim(),
        address: _addressController.text.trim(),
        preferredHospital: _hospitalController.text.trim(),
        contacts: contacts,
        language: _service.profile.language,
        vehicleInfo: _vehicleInfoController.text.trim(),
        helplineNumber: _helplineController.text.trim(),
        region: _selectedRegion,
      );

      _service.updateProfile(updated);

      if (widget.isFirstSetup) {
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const AppShell()),
            (route) => false,
          );
        }
        return;
      }

      setState(() {
        _isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(S.get('medical_saved'), style: const TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: AppColors.rescueTeal(context),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        final profile = _service.profile;
        return Scaffold(
          backgroundColor: AppColors.background(context),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            automaticallyImplyLeading: !widget.isFirstSetup,
            leading: widget.isFirstSetup
                ? null
                : IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded,
                        color: AppColors.primary(context), size: 20),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
            title: Text(
              widget.isFirstSetup
                  ? S.get('medical_completeProfile')
                  : widget.isReadOnly
                      ? S.get('medical_emergencyCard')
                      : S.get('medical_title'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.primary(context),
              ),
            ),
            centerTitle: true,
            actions: [
              if (!widget.isReadOnly && !widget.isFirstSetup)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: _isEditing
                          ? AppColors.critical(context)
                          : AppColors.rescueTeal(context),
                    ),
                    onPressed: () {
                      setState(() {
                        if (_isEditing) _initControllers();
                        _isEditing = !_isEditing;
                      });
                    },
                    icon: Icon(_isEditing ? Icons.close : Icons.edit_rounded, size: 16),
                    label: Text(
                      _isEditing ? S.get('medical_cancel') : S.get('medical_edit'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                )
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.background(context), AppColors.surface(context)],
              ),
            ),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeIn,
                child: _isEditing ? _buildEditorForm() : _buildViewer(profile),
              ),
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  VIEWER
  // ─────────────────────────────────────────────

  Widget _buildViewer(MedicalIDModel profile) {
    final String qrPayload =
        'Name:${profile.fullName}|Age:${profile.age}|Gender:${profile.gender}|Blood:${profile.bloodGroup}|Conditions:${profile.conditions}|Allergies:${profile.allergies}|Meds:${profile.medications}|Contacts:${profile.contacts.map((e) => '${e.name}(${e.phone})').join(',')}';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Identity Header Card ──────────────────────────
          _buildIdentityHeader(profile),
          const SizedBox(height: 20),

          // ── Section: Critical Data ────────────────────────
          _sectionLabel(S.get('medical_criticalData'), AppColors.critical(context)),
          const SizedBox(height: 10),

          _buildInfoCard(
            icon: Icons.bloodtype_rounded,
            label: S.get('medical_bloodGroup'),
            value: profile.bloodGroup,
            accentColor: AppColors.critical(context),
          ),
          const SizedBox(height: 10),
          _buildInfoCard(
            icon: Icons.warning_amber_rounded,
            label: S.get('medical_allergies'),
            value: profile.allergies.isNotEmpty
                ? profile.allergies
                : S.get('medical_noAllergies'),
            accentColor: AppColors.warning(context),
          ),
          const SizedBox(height: 10),
          _buildInfoCard(
            icon: Icons.healing_rounded,
            label: S.get('medical_conditions'),
            value: profile.conditions.isNotEmpty
                ? profile.conditions
                : S.get('medical_noConditions'),
            accentColor: AppColors.rescueTeal(context),
          ),
          const SizedBox(height: 10),
          _buildInfoCard(
            icon: Icons.medication_liquid_rounded,
            label: S.get('medical_medications'),
            value: profile.medications.isNotEmpty
                ? profile.medications
                : S.get('medical_noMedications'),
            accentColor: AppColors.volunteerPurple(context),
          ),
          const SizedBox(height: 10),
          _buildInfoCard(
            icon: Icons.local_hospital_rounded,
            label: S.get('medical_hospital'),
            value: profile.preferredHospital,
            accentColor: const Color(0xFF38BDF8),
          ),
          const SizedBox(height: 10),
          _buildInfoCard(
            icon: Icons.home_rounded,
            label: S.get('medical_address'),
            value: profile.address,
            accentColor: Colors.white38,
          ),
          const SizedBox(height: 24),

          // ── Emergency Contacts Link ───────────────────────
          if (!widget.isReadOnly)
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.rescueTeal(context).withValues(alpha: 0.15)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.tealDim(context),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.contacts_rounded,
                          color: AppColors.rescueTeal(context), size: 18),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.get('medical_emergencyContacts'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary(context),
                            ),
                          ),
                          Text(
                            '${profile.contacts.length} ${profile.contacts.length == 1 ? S.get('medical_contact') : S.get('medical_contacts')} ${S.get('medical_saved2')}',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: AppColors.rescueTeal(context), size: 22),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),

          // ── Section: Paramedic QR Card ────────────────────
          _sectionLabel(S.get('medical_paramedicScan'), AppColors.volunteerPurple(context)),
          const SizedBox(height: 10),
          _buildQrSection(qrPayload),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ── Identity Header ──────────────────────────────────
  Widget _buildIdentityHeader(MedicalIDModel profile) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.critical(context).withValues(alpha: 0.18),
            AppColors.redDim(context).withValues(alpha: 0.4),
          ],
        ),
        border: Border.all(color: AppColors.critical(context).withValues(alpha: 0.25), width: 1.2),
      ),
      child: Row(
        children: [
          // Avatar / Icon
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.critical(context).withValues(alpha: 0.15),
              border: Border.all(color: AppColors.critical(context).withValues(alpha: 0.5), width: 2),
            ),
            child: Icon(
              Icons.medical_services_rounded,
              color: AppColors.critical(context),
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName.toUpperCase(),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary(context),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Age ${profile.age}  ·  ${profile.gender}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.critical(context).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.critical(context).withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.critical(context),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        S.get('medical_idActive'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.critical(context),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Info Card ────────────────────────────────────────
  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant(context).withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.35),
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary(context),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── QR Section ───────────────────────────────────────
  Widget _buildQrSection(String qrPayload) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          // Header row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.volunteerPurple(context).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.qr_code_2_rounded,
                  color: AppColors.volunteerPurple(context),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.get('medical_emergencyQr'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary(context),
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      S.get('medical_scanAccess'),
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.onSurfaceVariant(context),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _qrExpanded = !_qrExpanded),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.volunteerPurple(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.volunteerPurple(context).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _qrExpanded ? S.get('medical_hide') : S.get('medical_show'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.volunteerPurple(context),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _qrExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.volunteerPurple(context),
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // QR Body
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            crossFadeState: _qrExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              children: [
                const SizedBox(height: 20),
                // QR Code centered in white card
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.volunteerPurple(context).withValues(alpha: 0.2),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: QRCodeWidget(
                      data: qrPayload,
                      size: 160.0,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Instruction row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 12,
                      color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.35),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      S.get('medical_scanInfo'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.35),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Data payload preview chips
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildDataChip('${S.get('medical_blood')} ${_service.profile.bloodGroup}',
                        AppColors.critical(context)),
                    _buildDataChip(
                        S.get('medical_allergiesIncluded'), AppColors.warning(context)),
                    _buildDataChip(
                        S.get('medical_medsIncluded'), AppColors.volunteerPurple(context)),
                    _buildDataChip(
                        '${_service.profile.contacts.length} ${S.get('medical_contactsLabel')}',
                        AppColors.rescueTeal(context)),
                  ],
                ),
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildDataChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, Color accentColor) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.4),
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  //  EDITOR FORM
  // ─────────────────────────────────────────────

  Widget _buildEditorForm() {
    return Form(
      key: _formKey,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          _editorSectionHeader(S.get('medical_personalId'), Icons.person_rounded,
              AppColors.rescueTeal(context)),
          const SizedBox(height: 12),
          _buildField(S.get('medical_fullName'), _nameController, Icons.badge_outlined),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _buildField(S.get('medical_age'), _ageController,
                      Icons.cake_outlined, isNumeric: true)),
              const SizedBox(width: 10),
              Expanded(
                  child: _buildField(
                      S.get('medical_gender'), _genderController, Icons.wc_outlined)),
            ],
          ),
          const SizedBox(height: 10),
          _buildField(S.get('medical_vehicleInfo'), _vehicleInfoController,
              Icons.directions_car_outlined),
          const SizedBox(height: 20),

          _editorSectionHeader(S.get('medical_clinicalTelemetry'), Icons.biotech_outlined,
              AppColors.critical(context)),
          const SizedBox(height: 12),
          _buildField(
              S.get('medical_bloodGroupField'), _bloodController, Icons.bloodtype_outlined),
          const SizedBox(height: 10),
          _buildField(S.get('medical_conditionsField'), _conditionsController,
              Icons.healing_outlined,
              maxLines: 2),
          const SizedBox(height: 10),
          _buildField(
              S.get('medical_allergiesField'), _allergiesController, Icons.warning_outlined,
              maxLines: 2),
          const SizedBox(height: 10),
          _buildField(S.get('medical_medicationsField'), _medicationsController,
              Icons.medication_outlined,
              maxLines: 2),
          const SizedBox(height: 10),
          _buildField(S.get('medical_addressField'), _addressController, Icons.home_outlined,
              maxLines: 2),
          const SizedBox(height: 10),
          _buildField(S.get('medical_hospitalField'), _hospitalController,
              Icons.local_hospital_outlined),
          const SizedBox(height: 20),

          _editorSectionHeader(S.get('medical_emergencySettings'), Icons.emergency_outlined,
              AppColors.secondaryContainer(context)),
          const SizedBox(height: 12),
          _buildRegionDropdown(),
          const SizedBox(height: 10),
          _buildField(S.get('medical_helplineNumber'), _helplineController,
              Icons.phone_in_talk_outlined),
          const SizedBox(height: 20),

          if (widget.isFirstSetup) ...[
            _editorSectionHeader(S.get('medical_emergencyContactsSection'), Icons.contacts_outlined,
                AppColors.warning(context)),
            const SizedBox(height: 12),
            _buildContactBlock(
                '${S.get('medical_contactN')} 1', _c1NameController!, _c1RelationController!, _c1PhoneController!),
            const SizedBox(height: 12),
            _buildContactBlock(
                '${S.get('medical_contactN')} 2', _c2NameController!, _c2RelationController!, _c2PhoneController!),
          ],
          const SizedBox(height: 28),

          // Save button
          SizedBox(
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.rescueTeal(context),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _saveForm,
              child: Text(
                widget.isFirstSetup ? S.get('medical_completeSetup') : S.get('medical_saveProfile'),
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    letterSpacing: 0.6),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _editorSectionHeader(String text, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isNumeric = false,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
      style: TextStyle(color: AppColors.primary(context), fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.38)),
        alignLabelWithHint: true,
        filled: true,
        fillColor: AppColors.surfaceContainerHigh(context),
        labelStyle: TextStyle(color: AppColors.onSurfaceVariant(context), fontSize: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.rescueTeal(context), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.critical(context)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.critical(context), width: 1.5),
        ),
      ),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? S.get('medical_required') : null,
    );
  }

  Widget _buildRegionDropdown() {
    const regions = ['PK', 'US', 'IN', 'UK', 'EU'];
    return DropdownButtonFormField<String>(
      value: regions.contains(_selectedRegion) ? _selectedRegion : 'PK',
      decoration: InputDecoration(
        labelText: S.get('medical_region'),
        prefixIcon: Icon(Icons.public_outlined, size: 18, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.38)),
        filled: true,
        fillColor: AppColors.surfaceContainerHigh(context),
        labelStyle: TextStyle(color: AppColors.onSurfaceVariant(context), fontSize: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.rescueTeal(context), width: 1.5),
        ),
      ),
      dropdownColor: AppColors.surfaceContainer(context),
      style: TextStyle(color: AppColors.primary(context), fontSize: 14, fontWeight: FontWeight.w600),
      items: regions.map((code) {
        return DropdownMenuItem(
          value: code,
          child: Text('${S.get('region_$code')} (${MedicalIDModel.helplineForRegion(code)})'),
        );
      }).toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() {
            _selectedRegion = value;
            _helplineController.text = MedicalIDModel.helplineForRegion(value);
          });
        }
      },
    );
  }

  Widget _buildContactBlock(
    String header,
    TextEditingController nameC,
    TextEditingController relationC,
    TextEditingController phoneC,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant(context).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            header,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 10),
          _buildField(S.get('medical_fullName'), nameC, Icons.person_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _buildField(S.get('contacts_relation'), relationC, Icons.people_outline)),
              const SizedBox(width: 10),
              Expanded(
                  child: _buildField(
                      S.get('contacts_phone'), phoneC, Icons.phone_outlined,
                      isNumeric: false)),
            ],
          ),
        ],
      ),
    );
  }
}
