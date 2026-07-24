import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:permission_handler/permission_handler.dart';
import '../utils/call_utils.dart';
import 'voice_alert_service.dart';

enum CallMode { notChosen, aiSpeak, userSpeak }

class EmergencyDetailsPayload {
  final double latitude;
  final double longitude;
  final String fullName;
  final int age;
  final String gender;
  final String vehicleInfo;
  final double speedKmh;
  final String bloodGroup;
  final String conditions;
  final String allergies;
  final String medications;
  final String language;

  const EmergencyDetailsPayload({
    required this.latitude,
    required this.longitude,
    required this.fullName,
    required this.age,
    required this.gender,
    required this.vehicleInfo,
    required this.speedKmh,
    required this.bloodGroup,
    required this.conditions,
    required this.allergies,
    required this.medications,
    required this.language,
  });
}

class AutoCallService {
  static final AutoCallService _instance = AutoCallService._internal();
  factory AutoCallService() => _instance;
  AutoCallService._internal();

  static const _audioChannel = MethodChannel('com.safepulse/audio');
  static const _callConnectDelay = Duration(seconds: 8);
  static const _messageRepeatDelay = Duration(seconds: 5);

  Future<bool> requestCallPermission() async {
    final status = await Permission.phone.request();
    return status.isGranted;
  }

  Future<void> executeEmergencyCall({
    required String helplineNumber,
    required bool aiSpeakEnabled,
    required EmergencyDetailsPayload details,
  }) async {
    final hasPermission = await requestCallPermission();

    if (!hasPermission) {
      debugPrint('[AutoCall] CALL_PHONE permission denied, falling back to dialer');
      await launchCall(helplineNumber);
      return;
    }

    try {
      await FlutterPhoneDirectCaller.callNumber(helplineNumber);
      debugPrint('[AutoCall] Call placed to $helplineNumber');
    } catch (e) {
      debugPrint('[AutoCall] Direct call failed: $e, falling back to dialer');
      await launchCall(helplineNumber);
      return;
    }

    if (!aiSpeakEnabled) return;

    try {
      await _enableSpeakerphone(true);
    } catch (e) {
      debugPrint('[AutoCall] Speakerphone toggle failed (non-fatal): $e');
    }

    await Future.delayed(_callConnectDelay);

    try {
      await _audioChannel.invokeMethod('setTtsStreamToCall');
    } catch (e) {
      debugPrint('[AutoCall] setTtsStreamToCall failed (non-fatal): $e');
    }

    final message = _buildEmergencyMessage(details);
    final tts = VoiceAlertService();
    await tts.speakCustom(message);

    await Future.delayed(_messageRepeatDelay);
    await tts.speakCustom(message);

    try {
      await _audioChannel.invokeMethod('restoreTtsStream');
    } catch (e) {
      debugPrint('[AutoCall] restoreTtsStream failed (non-fatal): $e');
    }
  }

  Future<void> _enableSpeakerphone(bool on) async {
    await _audioChannel.invokeMethod('setSpeakerphone', {'on': on});
  }

  String _buildEmergencyMessage(EmergencyDetailsPayload d) {
    if (d.language == 'ur') return _buildUrduMessage(d);
    return _buildEnglishMessage(d);
  }

  String _buildEnglishMessage(EmergencyDetailsPayload d) {
    final parts = <String>[
      'Emergency. This is an automated call from Safe Pulse.',
      'A road accident has been detected.',
      'Victim name: ${d.fullName}.',
      'Age: ${d.age}.',
      'Gender: ${d.gender}.',
    ];
    if (d.vehicleInfo.isNotEmpty) {
      parts.add('Vehicle: ${d.vehicleInfo}.');
    }
    parts.add('Speed at time of accident: ${d.speedKmh.toStringAsFixed(0)} kilometers per hour.');
    parts.add('Location: latitude ${d.latitude.toStringAsFixed(5)}, longitude ${d.longitude.toStringAsFixed(5)}.');
    parts.add('Blood group: ${d.bloodGroup}.');
    if (d.conditions.isNotEmpty) {
      parts.add('Medical conditions: ${d.conditions}.');
    }
    if (d.allergies.isNotEmpty) {
      parts.add('Allergies: ${d.allergies}.');
    }
    if (d.medications.isNotEmpty) {
      parts.add('Current medications: ${d.medications}.');
    }
    parts.add('Please send help immediately.');
    return parts.join(' ');
  }

  String _buildUrduMessage(EmergencyDetailsPayload d) {
    final parts = <String>[
      'ایمرجنسی۔ یہ سیف پلس کی خودکار کال ہے۔',
      'سڑک حادثے کا پتہ چلا ہے۔',
      'متاثرہ کا نام: ${d.fullName}۔',
      'عمر: ${d.age}۔',
      'جنس: ${d.gender}۔',
    ];
    if (d.vehicleInfo.isNotEmpty) {
      parts.add('گاڑی: ${d.vehicleInfo}۔');
    }
    parts.add('حادثے کے وقت رفتار: ${d.speedKmh.toStringAsFixed(0)} کلومیٹر فی گھنٹہ۔');
    parts.add('مقام: عرض البلد ${d.latitude.toStringAsFixed(5)}، طول البلد ${d.longitude.toStringAsFixed(5)}۔');
    parts.add('بلڈ گروپ: ${d.bloodGroup}۔');
    if (d.conditions.isNotEmpty) {
      parts.add('طبی حالات: ${d.conditions}۔');
    }
    if (d.allergies.isNotEmpty) {
      parts.add('الرجی: ${d.allergies}۔');
    }
    if (d.medications.isNotEmpty) {
      parts.add('ادویات: ${d.medications}۔');
    }
    parts.add('براہ کرم فوری مدد بھیجیں۔');
    return parts.join(' ');
  }
}
