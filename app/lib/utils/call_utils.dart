import 'package:url_launcher/url_launcher.dart';

Future<void> launchCall(String phoneNumber) async {
  if (phoneNumber.trim().isEmpty) return;
  final uri = Uri(scheme: 'tel', path: phoneNumber.trim());
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri);
  }
}
