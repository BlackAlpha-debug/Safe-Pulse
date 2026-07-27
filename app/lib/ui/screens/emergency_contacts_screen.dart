import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/components.dart';
import 'package:roadsos_app/ui/language.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/utils/call_utils.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  final _service = MedicalIDService();
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  final List<_ContactControllers> _controllers = [];

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _initControllers() {
    for (final c in _controllers) {
      c.dispose();
    }
    _controllers.clear();

    final contacts = _service.profile.contacts;
    if (contacts.isEmpty) {
      _controllers.add(_ContactControllers());
    } else {
      for (final contact in contacts) {
        _controllers.add(_ContactControllers(
          name: contact.name,
          relation: contact.relation,
          phone: contact.phone,
        ));
      }
    }
  }

  void _addContact() {
    if (_controllers.length >= 5) return;
    setState(() {
      _controllers.add(_ContactControllers());
    });
  }

  void _removeContact(int index) {
    if (_controllers.length <= 1) return;
    setState(() {
      _controllers[index].dispose();
      _controllers.removeAt(index);
    });
  }

  void _saveContacts() {
    if (!_formKey.currentState!.validate()) return;

    final contacts = _controllers
        .map((c) => EmergencyContact(
              name: c.name.text.trim(),
              relation: c.relation.text.trim(),
              phone: c.phone.text.trim(),
            ))
        .where((c) => c.name.isNotEmpty || c.phone.isNotEmpty)
        .toList();

    final current = _service.profile;
    _service.updateProfile(current.copyWith(contacts: contacts));

    setState(() => _isEditing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(S.get('contacts_saved'),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppColors.rescueTeal(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        final contacts = _service.profile.contacts;
        return Scaffold(
          backgroundColor: AppColors.background(context),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded,
                  color: AppColors.primary(context), size: 20),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              S.get('contacts_title'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.primary(context),
              ),
            ),
            centerTitle: true,
            actions: [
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
                      if (_isEditing) {
                        _initControllers();
                      }
                      _isEditing = !_isEditing;
                    });
                  },
                  icon: Icon(
                      _isEditing ? Icons.close : Icons.edit_rounded,
                      size: 16),
                  label: Text(
                    _isEditing ? S.get('contacts_cancel') : S.get('contacts_edit'),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
          body: _isEditing
              ? _buildEditor()
              : _buildViewer(contacts),
        );
      },
    );
  }

  Widget _buildViewer(List<EmergencyContact> contacts) {
    if (contacts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.contacts_outlined,
                size: 64,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            Text(
              S.get('contacts_noContacts'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              S.get('contacts_tapEdit'),
              style: TextStyle(
                fontSize: 13,
                color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.3),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: contacts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final contact = contacts[index];
        final initials = contact.name
            .split(' ')
            .map((w) => w.isNotEmpty ? w[0] : '')
            .take(2)
            .join()
            .toUpperCase();

        return GlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          borderColor: AppColors.rescueTeal(context).withValues(alpha: 0.15),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.tealDim(context),
                  border: Border.all(
                      color: AppColors.rescueTeal(context).withValues(alpha: 0.3)),
                ),
                child: Center(
                  child: Text(
                    initials.isNotEmpty ? initials : '?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.rescueTeal(context),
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
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary(context),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (contact.relation.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.tealDim(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              contact.relation,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.rescueTeal(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            contact.phone,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.onSurfaceVariant(context)
                                  .withValues(alpha: 0.7),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => launchCall(contact.phone),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.rescueTeal(context).withValues(alpha: 0.15),
                    border: Border.all(
                        color:
                            AppColors.rescueTeal(context).withValues(alpha: 0.3)),
                  ),
                  child: Icon(
                    Icons.call_rounded,
                    color: AppColors.rescueTeal(context),
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEditor() {
    return Form(
      key: _formKey,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          Row(
            children: [
              Icon(Icons.contacts_outlined,
                  size: 14, color: AppColors.warning(context)),
              const SizedBox(width: 8),
              Text(
                S.get('contacts_sectionTitle'),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.warning(context),
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                '${_controllers.length}/5',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(_controllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildContactBlock(index),
            );
          }),
          if (_controllers.length < 5)
            GestureDetector(
              onTap: _addContact,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.tealDim(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color:
                          AppColors.rescueTeal(context).withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded,
                        color: AppColors.rescueTeal(context), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      S.get('contacts_addContact'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.rescueTeal(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 28),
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
              onPressed: _saveContacts,
              child: Text(
                S.get('contacts_save'),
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

  Widget _buildContactBlock(int index) {
    final c = _controllers[index];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant(context).withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${S.get('contacts_contactN')} ${index + 1}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.5),
                ),
              ),
              const Spacer(),
              if (_controllers.length > 1)
                GestureDetector(
                  onTap: () => _removeContact(index),
                  child: Icon(Icons.remove_circle_outline,
                      size: 18,
                      color: AppColors.critical(context).withValues(alpha: 0.7)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _buildField(S.get('contacts_fullName'), c.name, Icons.person_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child:
                      _buildField(S.get('contacts_relation'), c.relation, Icons.people_outline)),
              const SizedBox(width: 10),
              Expanded(
                  child: _buildField(S.get('contacts_phone'), c.phone, Icons.phone_outlined)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildField(
      String label, TextEditingController controller, IconData icon) {
    return TextFormField(
      controller: controller,
      style: TextStyle(
          color: AppColors.primary(context), fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.onSurfaceVariant(context).withValues(alpha: 0.38)),
        filled: true,
        fillColor: AppColors.surfaceContainerHigh(context),
        labelStyle: TextStyle(color: AppColors.onSurfaceVariant(context), fontSize: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: AppColors.outlineVariant(context).withValues(alpha: 0.06)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: AppColors.rescueTeal(context), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.critical(context)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: AppColors.critical(context), width: 1.5),
        ),
      ),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? S.get('contacts_required') : null,
    );
  }
}

class _ContactControllers {
  final TextEditingController name;
  final TextEditingController relation;
  final TextEditingController phone;

  _ContactControllers({
    String name = '',
    String relation = '',
    String phone = '',
  })  : name = TextEditingController(text: name),
        relation = TextEditingController(text: relation),
        phone = TextEditingController(text: phone);

  void dispose() {
    name.dispose();
    relation.dispose();
    phone.dispose();
  }
}
