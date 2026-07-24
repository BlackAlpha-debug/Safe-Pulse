import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'auth_service.dart';

class EmergencyContact {
  String name;
  String relation;
  String phone;

  EmergencyContact({
    required this.name,
    required this.relation,
    required this.phone,
  });

  Map<String, String> toMap() {
    return {
      'name': name,
      'relation': relation,
      'phone': phone,
    };
  }

  factory EmergencyContact.fromMap(Map<String, dynamic> map) {
    return EmergencyContact(
      name: map['name'] ?? '',
      relation: map['relation'] ?? '',
      phone: map['phone'] ?? '',
    );
  }
}

class MedicalIDModel {
  String fullName;
  int age;
  String gender;
  String bloodGroup;
  String conditions;
  String allergies;
  String medications;
  String address;
  String preferredHospital;
  List<EmergencyContact> contacts;
  String language;
  String helplineNumber;
  String region;
  String vehicleInfo;

  static const Map<String, String> defaultHelplines = {
    'PK': '1122',
    'US': '911',
    'IN': '112',
    'UK': '999',
    'EU': '112',
  };

  static String helplineForRegion(String region) =>
      defaultHelplines[region] ?? '112';

  String get effectiveHelpline =>
      helplineNumber.isNotEmpty ? helplineNumber : helplineForRegion(region);

  MedicalIDModel({
    required this.fullName,
    required this.age,
    required this.gender,
    required this.bloodGroup,
    required this.conditions,
    required this.allergies,
    required this.medications,
    required this.address,
    required this.preferredHospital,
    required this.contacts,
    this.language = 'en',
    this.helplineNumber = '1122',
    this.region = 'PK',
    this.vehicleInfo = '',
  });

  MedicalIDModel copyWith({
    String? fullName,
    int? age,
    String? gender,
    String? bloodGroup,
    String? conditions,
    String? allergies,
    String? medications,
    String? address,
    String? preferredHospital,
    List<EmergencyContact>? contacts,
    String? language,
    String? helplineNumber,
    String? region,
    String? vehicleInfo,
  }) {
    return MedicalIDModel(
      fullName: fullName ?? this.fullName,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      conditions: conditions ?? this.conditions,
      allergies: allergies ?? this.allergies,
      medications: medications ?? this.medications,
      address: address ?? this.address,
      preferredHospital: preferredHospital ?? this.preferredHospital,
      contacts: contacts ?? this.contacts,
      language: language ?? this.language,
      helplineNumber: helplineNumber ?? this.helplineNumber,
      region: region ?? this.region,
      vehicleInfo: vehicleInfo ?? this.vehicleInfo,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'age': age,
      'gender': gender,
      'bloodGroup': bloodGroup,
      'conditions': conditions,
      'allergies': allergies,
      'medications': medications,
      'address': address,
      'preferredHospital': preferredHospital,
      'contacts': contacts.map((c) => c.toMap()).toList(),
      'language': language,
      'helplineNumber': helplineNumber,
      'region': region,
      'vehicleInfo': vehicleInfo,
    };
  }

  factory MedicalIDModel.fromMap(Map<String, dynamic> map) {
    return MedicalIDModel(
      fullName: map['fullName'] ?? '',
      age: map['age'] ?? 0,
      gender: map['gender'] ?? '',
      bloodGroup: map['bloodGroup'] ?? '',
      conditions: map['conditions'] ?? '',
      allergies: map['allergies'] ?? '',
      medications: map['medications'] ?? '',
      address: map['address'] ?? '',
      preferredHospital: map['preferredHospital'] ?? '',
      contacts: (map['contacts'] as List<dynamic>?)
              ?.map((c) => EmergencyContact.fromMap(Map<String, dynamic>.from(c)))
              .toList() ??
          [],
      language: map['language'] ?? 'en',
      helplineNumber: map['helplineNumber'] ?? '1122',
      region: map['region'] ?? 'PK',
      vehicleInfo: map['vehicleInfo'] ?? '',
    );
  }

  factory MedicalIDModel.empty() {
    return MedicalIDModel(
      fullName: '',
      age: 0,
      gender: '',
      bloodGroup: '',
      conditions: '',
      allergies: '',
      medications: '',
      address: '',
      preferredHospital: '',
      contacts: [],
    );
  }
}

class MedicalIDService extends ChangeNotifier {
  static final MedicalIDService _instance = MedicalIDService._internal();
  factory MedicalIDService() => _instance;
  MedicalIDService._internal();

  MedicalIDModel _profile = MedicalIDModel.empty();

  MedicalIDModel get profile => _profile;
  bool _profileLoaded = false;
  bool get profileLoaded => _profileLoaded;

  bool get isProfileComplete =>
      _profile.fullName.isNotEmpty &&
      _profile.bloodGroup.isNotEmpty &&
      _profile.age > 0 &&
      _profile.contacts.isNotEmpty &&
      _profile.contacts.any((c) => c.phone.isNotEmpty);

  Future<void> loadProfile() async {
    final uid = AuthService().uid;
    if (uid == null) return;

    try {
      if (Firebase.apps.isEmpty) return;
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (doc.exists && doc.data() != null) {
        _profile = MedicalIDModel.fromMap(doc.data()!);
      } else {
        _profile = MedicalIDModel(
          fullName: AuthService().currentUser?.displayName ?? '',
          age: 0,
          gender: '',
          bloodGroup: '',
          conditions: '',
          allergies: '',
          medications: '',
          address: '',
          preferredHospital: '',
          contacts: [],
        );
        await _saveToFirestore();
      }
      _profileLoaded = true;
      notifyListeners();
    } catch (e) {
      _profileLoaded = true;
      debugPrint('[MedicalID] Failed to load profile: $e');
    }
  }

  Future<void> updateProfile(MedicalIDModel newProfile) async {
    _profile = newProfile;
    notifyListeners();
    await _saveToFirestore();
  }

  Future<void> _saveToFirestore() async {
    final uid = AuthService().uid;
    if (uid == null) return;

    try {
      if (Firebase.apps.isEmpty) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(_profile.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('[MedicalID] Failed to save profile: $e');
    }
  }
}
