import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase — requires google-services.json (Android) or
  // GoogleService-Info.plist (iOS) to be placed in the respective platform dirs.
  // For development without a Firebase project, the app will still launch
  // but Firebase-dependent features (Firestore, etc.) will not work.
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[Warning] Firebase initialization failed: $e');
  }

  runApp(const RoadSoSApp());
}

class RoadSoSApp extends StatelessWidget {
  const RoadSoSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RoadSoS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935), // Emergency red
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const RoadSoSHomePage(),
    );
  }
}

class RoadSoSHomePage extends StatelessWidget {
  const RoadSoSHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          'RoadSoS',
          style: TextStyle(
            color: Color(0xFFE53935),
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.emergency,
              color: Color(0xFFE53935),
              size: 80,
            ),
            const SizedBox(height: 24),
            const Text(
              'Road Safety System',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Accident Detection Engine Active',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE53935),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text(
                'Start Monitoring',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Detection Engine Starting...'),
                    backgroundColor: Color(0xFFE53935),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
