import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class InviteRequestsScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text("Invites")),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection("sessions")
            .where("customerId", isEqualTo: uid)
            .where("status", isEqualTo: "pending")
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const CircularProgressIndicator();
          final invites = snapshot.data!.docs;
          if (invites.isEmpty) {
            return const Center(child: Text("No pending invites"));
          }
          return ListView.builder(
            itemCount: invites.length,
            itemBuilder: (context, i) {
              final invite = invites[i];
              return Card(
                margin: const EdgeInsets.all(12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Invite from Rider", style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text("Email: ${invite['riderEmail']}"),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text("Decline"),
                            onPressed: () {
                              invite.reference.update({"status": "declined"});
                            },
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                            child: const Text("Accept"),
                            onPressed: () {
                              invite.reference.update({
                                "status": "accepted",
                                "acceptedAt": FieldValue.serverTimestamp(),
                              });
                              // Navigate to MapScreen
                            },
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
