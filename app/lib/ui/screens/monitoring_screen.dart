import 'package:flutter/material.dart';
import 'package:roadsos_app/ui/theme.dart';

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LifePulseColors.background,
      appBar: AppBar(
        title: const Text('Monitoring'),
        centerTitle: true,
        backgroundColor: LifePulseColors.surface.withOpacity(0.8),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.sensors,
              size: 64,
              color: LifePulseColors.onSurfaceVariant.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            const Text(
              'Monitoring',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: LifePulseColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Coming soon',
              style: TextStyle(
                fontSize: 16,
                color: LifePulseColors.onSurfaceVariant.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
