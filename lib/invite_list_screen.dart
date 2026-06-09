import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'map_tracking_screen.dart'; // <-- make sure this file exists

class InviteListScreen extends StatelessWidget {
  final String email; // current user's email

  const InviteListScreen({super.key, required this.email});

  Future<void> _updateInviteStatus(
      BuildContext context, String docId, String status, String senderEmail) async {
    await FirebaseFirestore.instance
        .collection('invites')
        .doc(docId)
        .update({'status': status});

    if (status == 'accepted') {
      // 🔹 Navigate to map tracking screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MapTrackingScreen(
            inviteId: docId,
            currentUserEmail: email, // recipient (B)
            otherUserEmail: senderEmail, // inviter (A)
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('invites')
        .where('recipientEmail', isEqualTo: email)
        .orderBy('timestamp', descending: true);

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Text(
              "No incoming invites",
              style: TextStyle(fontSize: 18, color: Colors.black54),
            ),
          );
        }

        final invites = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: invites.length,
          itemBuilder: (context, index) {
            final invite = invites[index];
            final senderEmail = invite['senderEmail'] ?? 'Unknown';
            final status = invite['status'] ?? 'pending';
            final docId = invite.id;

            return Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 5,
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                title: Text(senderEmail,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("Status: $status"),
                trailing: status == 'pending'
                    ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check, color: Colors.green),
                      onPressed: () => _updateInviteStatus(
                          context, docId, 'accepted', senderEmail),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: () =>
                          _updateInviteStatus(context, docId, 'declined', senderEmail),
                    ),
                  ],
                )
                    : Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: status == 'accepted'
                        ? Colors.green
                        : Colors.red,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
