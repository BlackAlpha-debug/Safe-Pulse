import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:roadsos_app/ui/theme.dart';
import 'package:roadsos_app/ui/app_shell.dart';
import 'package:roadsos_app/ui/screens/auth_screen.dart';
import 'package:roadsos_app/ui/screens/medical_id_screen.dart';
import 'package:roadsos_app/accident_detection/engine_builder.dart';
import 'package:roadsos_app/accident_detection/engine/detection_engine.dart';
import 'package:roadsos_app/emergency_handling/emergency_service.dart';
import 'package:roadsos_app/services/medical_id_service.dart';
import 'package:roadsos_app/ui/language.dart';

late final DetectionEngine globalDetectionEngine;
late final EmergencyService globalEmergencyService;
final ThemeNotifier themeNotifier = ThemeNotifier();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[Warning] Firebase initialization failed: $e');
  }

  globalDetectionEngine = await EngineBuilder.build(
    confidenceThreshold: 0.7,
    eventCorrelationWindow: const Duration(seconds: 90),
  );

  globalEmergencyService = EmergencyService(
    detectionEngine: globalDetectionEngine,
  );

  globalEmergencyService.listen();

  runApp(const LifePulseApp());
}

class LifePulseApp extends StatelessWidget {
  const LifePulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Safe Pulse',
          debugShowCheckedModeBanner: false,
          theme: LifePulseTheme.light,
          darkTheme: LifePulseTheme.dark,
          themeMode: mode,
          home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: LifePulseColors.background,
              body: Center(
                child: CircularProgressIndicator(color: LifePulseColors.secondaryContainer),
              ),
            );
          }

          if (snapshot.hasData) {
            return const _ProfileGate();
          }

          return const AuthScreen();
        },
      ),
    );
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate();

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = _loadProfileAndLanguage();
  }

  Future<void> _loadProfileAndLanguage() async {
    await MedicalIDService().loadProfile();
    final savedLang = MedicalIDService().profile.language;
    if (savedLang == 'ur' || savedLang == 'en') {
      languageNotifier.value = savedLang;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: LifePulseColors.background,
            body: Center(
              child: CircularProgressIndicator(color: LifePulseColors.secondaryContainer),
            ),
          );
        }

        if (MedicalIDService().isProfileComplete) {
          return const AppShell();
        }

        return const MedicalIDScreen(isReadOnly: false, isFirstSetup: true);
      },
    );
  }
}
