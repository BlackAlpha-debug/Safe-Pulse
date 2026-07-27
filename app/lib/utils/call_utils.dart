import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';

Future<void> launchCall(String phoneNumber) async {
  final number = phoneNumber.trim();
  if (number.isEmpty) return;

  try {
    final uri = Uri(scheme: 'tel', path: number);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return;
  } catch (e) {
    debugPrint('[CallUtils] tel: URI failed: $e');
  }

  try {
    await FlutterPhoneDirectCaller.callNumber(number);
  } catch (e) {
    debugPrint('[CallUtils] Direct call also failed: $e');
  }
}
