import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/components/qr_code_painter.dart';
import 'package:roadsos_app/services/medical_id_service.dart';

class MedicalIDScreen extends StatefulWidget {
  final bool isReadOnly; // Paramedics see read-only mode from lockscreen/overlay

  const MedicalIDScreen({
    super.key,
    this.isReadOnly = false,
  });

  @override
  State<MedicalIDScreen> createState() => _MedicalIDScreenState();
}

class _MedicalIDScreenState extends State<MedicalIDScreen> {
  final _service = MedicalIDService();
  bool _isEditing = false;
  bool _showQRCode = false;

  // Form keys and controllers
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

  // Contact controllers
  late TextEditingController _c1NameController;
  late TextEditingController _c1RelationController;
  late TextEditingController _c1PhoneController;
  late TextEditingController _c2NameController;
  late TextEditingController _c2RelationController;
  late TextEditingController _c2PhoneController;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _initControllers() {
    final profile = _service.profile;
    _nameController = TextEditingController(text: profile.fullName);
    _ageController = TextEditingController(text: profile.age.toString());
    _genderController = TextEditingController(text: profile.gender);
    _bloodController = TextEditingController(text: profile.bloodGroup);
    _conditionsController = TextEditingController(text: profile.conditions);
    _allergiesController = TextEditingController(text: profile.allergies);
    _medicationsController = TextEditingController(text: profile.medications);
    _addressController = TextEditingController(text: profile.address);
    _hospitalController = TextEditingController(text: profile.preferredHospital);

    // Initializing contacts (handles up to 2 for simplicity)
    final c1 = profile.contacts.isNotEmpty ? profile.contacts[0] : EmergencyContact(name: '', relation: '', phone: '');
    final c2 = profile.contacts.length > 1 ? profile.contacts[1] : EmergencyContact(name: '', relation: '', phone: '');

    _c1NameController = TextEditingController(text: c1.name);
    _c1RelationController = TextEditingController(text: c1.relation);
    _c1PhoneController = TextEditingController(text: c1.phone);
    _c2NameController = TextEditingController(text: c2.name);
    _c2RelationController = TextEditingController(text: c2.relation);
    _c2PhoneController = TextEditingController(text: c2.phone);
  }

  void _disposeControllers() {
    _nameController.dispose();
    _ageController.dispose();
    _genderController.dispose();
    _bloodController.dispose();
    _conditionsController.dispose();
    _allergiesController.dispose();
    _medicationsController.dispose();
    _addressController.dispose();
    _hospitalController.dispose();

    _c1NameController.dispose();
    _c1RelationController.dispose();
    _c1PhoneController.dispose();
    _c2NameController.dispose();
    _c2RelationController.dispose();
    _c2PhoneController.dispose();
  }

  void _saveForm() {
    if (_formKey.currentState!.validate()) {
      final updatedProfile = MedicalIDModel(
        fullName: _nameController.text.trim(),
        age: int.tryParse(_ageController.text.trim()) ?? 24,
        gender: _genderController.text.trim(),
        bloodGroup: _bloodController.text.trim(),
        conditions: _conditionsController.text.trim(),
        allergies: _allergiesController.text.trim(),
        medications: _medicationsController.text.trim(),
        address: _addressController.text.trim(),
        preferredHospital: _hospitalController.text.trim(),
        contacts: [
          EmergencyContact(
            name: _c1NameController.text.trim(),
            relation: _c1RelationController.text.trim(),
            phone: _c1PhoneController.text.trim(),
          ),
          EmergencyContact(
            name: _c2NameController.text.trim(),
            relation: _c2RelationController.text.trim(),
            phone: _c2PhoneController.text.trim(),
          ),
        ],
      );

      setState(() {
        _service.updateProfile(updatedProfile);
        _isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Medical ID saved successfully.', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: RoadSoSColors.rescueTeal,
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
          appBar: AppBar(
            title: const Text('MEDICAL ID EMERGENCY CARD'),
            actions: [
              if (!widget.isReadOnly)
                IconButton(
                  icon: Icon(_isEditing ? Icons.close : Icons.edit),
                  onPressed: () {
                    setState(() {
                      if (_isEditing) {
                        _initControllers(); // Revert edits
                      }
                      _isEditing = !_isEditing;
                    });
                  },
                )
            ],
          ),
          body: Stack(
            children: [
              // Background Gradient
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: Theme.of(context).brightness == Brightness.dark
                        ? [RoadSoSColors.bgDeepDark, const Color(0xFF03070E)]
                        : [RoadSoSColors.bgDeepLight, const Color(0xFFE2E7F0)],
                  ),
                ),
              ),

              SafeArea(
                child: _isEditing ? _buildEditorForm() : _buildViewer(profile),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  //  MEDICAL CARD VIEWER STATE
  // ─────────────────────────────────────────────

  Widget _buildViewer(MedicalIDModel profile) {
    // Generate raw string payload for the QR Code containing medical telemetry
    final String qrPayload = 'Name:${profile.fullName}|Blood:${profile.bloodGroup}|Allergies:${profile.allergies}|Medications:${profile.medications}|Contacts:${profile.contacts.map((e) => '${e.name}(${e.phone})').join(',')}';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Apple Health-style Red Medical Header Badge
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: RoadSoSColors.redDim,
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  color: RoadSoSColors.critical,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.fullName.toUpperCase(),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Age: ${profile.age}  |  Gender: ${profile.gender}',
                    style: const TextStyle(
                      color: RoadSoSColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              )
            ],
          ),
          const SizedBox(height: 24),

          // Primary Medical Details Grid
          const Text(
            'CRITICAL EMERGENCY DATA',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),

          // Blood Group Card
          _buildMedicalCard(
            title: 'BLOOD GROUP',
            value: profile.bloodGroup,
            icon: Icons.bloodtype_rounded,
            accentColor: RoadSoSColors.critical,
          ),
          const SizedBox(height: 12),

          // Allergies Card
          _buildMedicalCard(
            title: 'ALLERGIES',
            value: profile.allergies.isNotEmpty ? profile.allergies : 'No Known Allergies',
            icon: Icons.warning_rounded,
            accentColor: RoadSoSColors.warning,
          ),
          const SizedBox(height: 12),

          // Medical Conditions Card
          _buildMedicalCard(
            title: 'MEDICAL CONDITIONS',
            value: profile.conditions.isNotEmpty ? profile.conditions : 'No Chronic Conditions',
            icon: Icons.healing_rounded,
            accentColor: RoadSoSColors.success,
          ),
          const SizedBox(height: 12),

          // Medications Card
          _buildMedicalCard(
            title: 'ACTIVE MEDICATIONS',
            value: profile.medications.isNotEmpty ? profile.medications : 'No Active Medications',
            icon: Icons.medication_rounded,
            accentColor: RoadSoSColors.rescueTeal,
          ),
          const SizedBox(height: 12),

          // Address Card
          _buildMedicalCard(
            title: 'HOME ADDRESS',
            value: profile.address,
            icon: Icons.home_rounded,
            accentColor: Colors.white24,
          ),
          const SizedBox(height: 24),

          // Emergency Contacts Section
          const Text(
            'EMERGENCY CONTACTS (TWILIO FAILSAFE)',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),

          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: profile.contacts.map((contact) {
                return Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: RoadSoSColors.redDim,
                        child: Icon(Icons.phone, color: RoadSoSColors.critical, size: 16),
                      ),
                      title: Text(contact.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${contact.relation} • ${contact.phone}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.call, color: RoadSoSColors.rescueTeal),
                        onPressed: () {}, // Trigger calls via launcher if allowed
                      ),
                    ),
                    if (profile.contacts.indexOf(contact) < profile.contacts.length - 1)
                      const Divider(),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),

          // QR Code Card for Paramedic Scanner
          const Text(
            'PARAMEDIC QR ACCESS CARD',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: RoadSoSColors.textSecondary, letterSpacing: 1.0),
          ),
          const SizedBox(height: 10),

          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.qr_code_2_rounded, size: 20, color: RoadSoSColors.rescueTeal),
                        SizedBox(width: 8),
                        Text(
                          'DYNAMIC EMERGENCY QR CODE',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Switch(
                      value: _showQRCode,
                      activeColor: RoadSoSColors.rescueTeal,
                      onChanged: (val) {
                        setState(() {
                          _showQRCode = val;
                        });
                      },
                    )
                  ],
                ),
                if (_showQRCode) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 8, spreadRadius: 1)
                        ],
                      ),
                      child: QRCodeWidget(
                        data: qrPayload,
                        size: 140.0,
                        color: Colors.black, // draw blocks in black
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Responders can scan this code to import your medical metadata instantly to their dispatch systems.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: RoadSoSColors.textSecondary),
                  )
                ],
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildMedicalCard({
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accentColor, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: RoadSoSColors.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  MEDICAL CARD EDITOR STATE
  // ─────────────────────────────────────────────

  Widget _buildEditorForm() {
    return Form(
      key: _formKey,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'PERSONAL GENERAL IDENTIFICATION',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 12),
          _buildTextField('Full Name', _nameController),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildTextField('Age', _ageController, isNumeric: true)),
              const SizedBox(width: 12),
              Expanded(child: _buildTextField('Gender', _genderController)),
            ],
          ),
          const SizedBox(height: 24),

          Text(
            'CLINICAL MEDICAL TELEMETRY',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 12),
          _buildTextField('Blood Group', _bloodController),
          const SizedBox(height: 12),
          _buildTextField('Chronic Medical Conditions', _conditionsController, maxLines: 2),
          const SizedBox(height: 12),
          _buildTextField('Known Allergies', _allergiesController, maxLines: 2),
          const SizedBox(height: 12),
          _buildTextField('Active Medications', _medicationsController, maxLines: 2),
          const SizedBox(height: 12),
          _buildTextField('Primary Home Address', _addressController, maxLines: 2),
          const SizedBox(height: 12),
          _buildTextField('Preferred Emergency Hospital', _hospitalController),
          const SizedBox(height: 24),

          Text(
            'EMERGENCY TELEMETRY CONTACTS',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 12),
          _buildContactFields('Contact 1', _c1NameController, _c1RelationController, _c1PhoneController),
          const SizedBox(height: 16),
          _buildContactFields('Contact 2', _c2NameController, _c2RelationController, _c2PhoneController),
          const SizedBox(height: 32),

          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: RoadSoSColors.rescueTeal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _saveForm,
              child: const Text(
                'SAVE MEDICAL ID PROFILE',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 0.5),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, {bool isNumeric = false, int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Field cannot be empty.';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: true,
      ),
    );
  }

  Widget _buildContactFields(
    String header,
    TextEditingController nameC,
    TextEditingController relationC,
    TextEditingController phoneC,
  ) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(header, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 10),
          _buildTextField('Full Name', nameC),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildTextField('Relation', relationC)),
              const SizedBox(width: 10),
              Expanded(child: _buildTextField('Phone Number', phoneC)),
            ],
          ),
        ],
      ),
    );
  }
}
