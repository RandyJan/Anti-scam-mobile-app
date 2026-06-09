import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // for formatting timestamp

class AdminReportVerificationScreen extends StatefulWidget {
  const AdminReportVerificationScreen({super.key});

  @override
  State<AdminReportVerificationScreen> createState() =>
      _AdminReportVerificationScreenState();
}

class _AdminReportVerificationScreenState
    extends State<AdminReportVerificationScreen> {
  final firestore = FirebaseFirestore.instance;
  final adminEmail = FirebaseAuth.instance.currentUser?.email;

  Future<void> _updateStatus(
      String docId,
      String status, {
        String? notes,
      }) async {
    await firestore.collection('reports').doc(docId).update({
      'status': status,
      'verified_by': adminEmail,
      'verified_at': FieldValue.serverTimestamp(),
      'admin_notes': notes,
    });
  }

  /// Show fullscreen image with pinch-to-zoom
  void _showFullscreenImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: EdgeInsets.zero,
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(child: CircularProgressIndicator());
                },
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                      child: Icon(Icons.broken_image,
                          color: Colors.white, size: 50));
                },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: firestore
          .collection('reports')
          // .where('status', isEqualTo: 'pending')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No pending reports'));
        }

        final reports = snapshot.data!.docs;

        return ListView.builder(
          itemCount: reports.length,
          itemBuilder: (context, index) {
            final doc = reports[index];
            final data = doc.data() as Map<String, dynamic>;

            final reporter = data['reporter'] ?? 'Unknown';
            final reported = data['reported'] ?? 'Unknown';
            final timestamp = data['timestamp'] != null
                ? (data['timestamp'] as Timestamp).toDate()
                : null;
            final formattedTime = timestamp != null
                ? DateFormat('yyyy-MM-dd HH:mm').format(timestamp)
                : 'Unknown';
            final location = data['reported_last_location'];
            final lat = location != null ? location['lat'] : null;
            final lng = location != null ? location['lng'] : null;

            return Card(
              margin: const EdgeInsets.all(12),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Text(
                      'Scam Report',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Reporter & Reported
                    Row(
                      children: [
                        Expanded(child: Text('Reporter: $reporter')),
                        Expanded(child: Text('Reported: $reported')),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Timestamp
                    Text('Reported at: $formattedTime'),
                    const SizedBox(height: 8),

                    // Location
                    if (lat != null && lng != null)
                      Text(
                          'Last location: (${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)})'),
                    const SizedBox(height: 8),

                    // Details
                    Text(
                      data['details'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 10),

                    // Proof images with tap-to-view
                    if (data['proof_images'] != null)
                      Wrap(
                        spacing: 8,
                        children: (data['proof_images'] as List)
                            .map<Widget>(
                              (url) => GestureDetector(
                            onTap: () => _showFullscreenImage(url),
                            child: Image.network(
                              url,
                              width: 80,
                              height: 80,
                              fit: BoxFit.cover,
                            ),
                          ),
                        )
                            .toList(),
                      ),
                    const SizedBox(height: 12),

                    // Action buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          icon:
                          const Icon(Icons.close, color: Colors.redAccent),
                          label: const Text('Reject'),
                          onPressed: () => _updateStatus(
                            doc.id,
                            'rejected',
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.check),
                          label: const Text('Verify'),
                          onPressed: () => _updateStatus(
                            doc.id,
                            'verified',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
