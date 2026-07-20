import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/app_shell.dart';
import 'package:roadsos_app/ui/screens/auth_screen.dart';
import 'package:roadsos_app/accident_detection/engine_builder.dart';
import 'package:roadsos_app/accident_detection/engine/detection_engine.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';

late final DetectionEngine globalDetectionEngine;
late final EmergencyService globalEmergencyService;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[Warning] Firebase initialization failed: $e');
  }

  globalDetectionEngine = EngineBuilder.build(
    confidenceThreshold: 0.7,
    eventCorrelationWindow: const Duration(seconds: 90),
  );

  globalEmergencyService = EmergencyService(
    detectionEngine: globalDetectionEngine,
  );

  globalEmergencyService.listen();

  runApp(const RoadSoSApp());
}

class RoadSoSApp extends StatelessWidget {
  const RoadSoSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RoadSoS',
      debugShowCheckedModeBanner: false,
      theme: RoadSoSTheme.dark,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: RoadSoSColors.bgDeepDark,
              body: Center(
                child: CircularProgressIndicator(color: RoadSoSColors.critical),
              ),
            );
          }

          if (snapshot.hasData) {
            MedicalIDService().loadProfile();
            return const AppShell();
          }

          return const AuthScreen();
        },
      ),
    );
  }
}
