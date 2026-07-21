import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HelperResponseScreen extends StatefulWidget {
  final String incidentId;
  final String helperUid;
  final double distanceMeters;
  final String? city;

  const HelperResponseScreen({
    super.key,
    required this.incidentId,
    required this.helperUid,
    required this.distanceMeters,
    this.city,
  });

  @override
  State<HelperResponseScreen> createState() => _HelperResponseScreenState();
}

class _HelperResponseScreenState extends State<HelperResponseScreen> {
  bool _isLoading = false;
  bool _responded = false;
  bool _accepted = false;
  String _message = '';

  Future<void> _respond(bool accepted) async {
    setState(() => _isLoading = true);

    try {
      final firestore = FirebaseFirestore.instance;

      if (accepted) {
        await firestore.runTransaction((transaction) async {
          final incidentRef = firestore.collection('incidents').doc(widget.incidentId);
          final incidentDoc = await transaction.get(incidentRef);

          if (!incidentDoc.exists) throw Exception('Incident not found');

          final data = incidentDoc.data()!;
          final slots = (data['helperSlots'] as num?)?.toInt() ?? 0;
          if (slots >= 3) throw Exception('All helper slots are filled');

          transaction.update(incidentRef, {
            'helperSlots': slots + 1,
            'acceptedHelpers': FieldValue.arrayUnion([
              {
                'uid': widget.helperUid,
                'distance': widget.distanceMeters,
                'acceptedAt': DateTime.now().toIso8601String(),
              }
            ]),
          });

          final missionRef = firestore.collection('missions').doc(
            'mission_${widget.incidentId}_${widget.helperUid}',
          );
          transaction.set(missionRef, {
            'incidentId': widget.incidentId,
            'helperId': widget.helperUid,
            'status': 'ASSIGNED',
            'assignedAt': DateTime.now().toIso8601String(),
          });
        });

        await firestore.collection('helpers').doc(widget.helperUid).update({
          'status': 'BUSY',
          'activeMissionId': widget.incidentId,
        });
      }

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _responded = true;
        _accepted = accepted;
        _message = accepted ? 'You have been assigned.' : 'Response recorded.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _responded = true;
        _accepted = false;
        _message = e.toString().contains('slots are filled')
            ? 'All helper slots are already filled.'
            : 'Failed to respond. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFFE53935).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE53935), width: 3),
                ),
                child: const Icon(Icons.emergency, color: Color(0xFFE53935), size: 64),
              ),
              const SizedBox(height: 32),
              const Text(
                'ACCIDENT NEARBY',
                style: TextStyle(
                  color: Color(0xFFE53935),
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'Someone needs help ${widget.distanceMeters.toStringAsFixed(0)}m away'
                '${widget.city != null ? ' in ${widget.city}' : ''}.',
                style: const TextStyle(color: Colors.white70, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Can you respond?',
                style: TextStyle(color: Colors.grey[500], fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 56),
              if (_responded) ...[
                Icon(
                  _accepted ? Icons.check_circle_outline : Icons.cancel_outlined,
                  color: _accepted ? const Color(0xFF43A047) : Colors.grey,
                  size: 72,
                ),
                const SizedBox(height: 16),
                Text(
                  _message,
                  style: TextStyle(
                    color: _accepted ? const Color(0xFF43A047) : Colors.grey[400],
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close', style: TextStyle(color: Colors.white54)),
                ),
              ] else if (_isLoading) ...[
                const CircularProgressIndicator(color: Color(0xFFE53935)),
                const SizedBox(height: 16),
                const Text('Sending response...', style: TextStyle(color: Colors.white54)),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE53935),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 6,
                    ),
                    icon: const Icon(Icons.directions_run, size: 24),
                    label: const Text(
                      'ACCEPT — I\'m Responding',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _respond(true),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white54,
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.close, size: 20),
                    label: const Text('DECLINE', style: TextStyle(fontSize: 15)),
                    onPressed: () => _respond(false),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
