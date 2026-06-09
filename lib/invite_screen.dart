import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'map_tracking_screen.dart';

class InviteScreen extends StatefulWidget {
  final String userEmail;
  const InviteScreen({super.key, required this.userEmail});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final TextEditingController _emailController = TextEditingController();
  String? _currentUserName;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUserName();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  /// Fetch current user name
  Future<void> _fetchCurrentUserName() async {
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .where('email', isEqualTo: widget.userEmail)
        .limit(1)
        .get();

    if (userDoc.docs.isNotEmpty) {
      setState(() {
        _currentUserName = userDoc.docs.first['name'];
      });
    }
  }

  /// Send an invite
  Future<void> _sendInvite() async {
    final inviteEmail = _emailController.text.trim();
    if (inviteEmail.isEmpty) return;

    // Fetch recipient name
    final recipientDoc = await FirebaseFirestore.instance
        .collection('users')
        .where('email', isEqualTo: inviteEmail)
        .limit(1)
        .get();

    String recipientName = inviteEmail; // fallback
    if (recipientDoc.docs.isNotEmpty) {
      recipientName = recipientDoc.docs.first['name'];
    }

    await FirebaseFirestore.instance.collection('invites').add({
      'senderEmail': widget.userEmail,
      'senderName': _currentUserName ?? widget.userEmail,
      'recipientEmail': inviteEmail,
      'recipientName': recipientName,
      'status': 'pending',
      'timestamp': FieldValue.serverTimestamp(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Invite sent to $recipientName")),
    );
    _emailController.clear();
  }

  /// Accept an invite
  Future<void> _acceptInvite(String inviteId, String senderEmail) async {
    await FirebaseFirestore.instance.collection('invites').doc(inviteId).update({
      'status': 'accepted',
    });

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapTrackingScreen(
          inviteId: inviteId,
          currentUserEmail: widget.userEmail,
          otherUserEmail: senderEmail,
        ),
      ),
    );
  }

  /// Delete an invite
  Future<void> _deleteInvite(String inviteId) async {
    await FirebaseFirestore.instance.collection('invites').doc(inviteId).delete();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Invite deleted")),
    );
  }

  /// Open tracking screen
  void _openTracking(String inviteId, String otherUserEmail) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapTrackingScreen(
          inviteId: inviteId,
          currentUserEmail: widget.userEmail,
          otherUserEmail: otherUserEmail,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sentInvitesRef = FirebaseFirestore.instance
        .collection('invites')
        .where('senderEmail', isEqualTo: widget.userEmail);

    final receivedInvitesRef = FirebaseFirestore.instance
        .collection('invites')
        .where('recipientEmail', isEqualTo: widget.userEmail);

    return Scaffold(
      appBar: AppBar(title: Text("Invites (${_currentUserName ?? widget.userEmail})")),
      body: Column(
        children: [
          // --- Invite sending form ---
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: "Enter recipient email",
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _sendInvite,
                  child: const Text("Send"),
                ),
              ],
            ),
          ),
          const Divider(),

          Expanded(
            child: ListView(
              children: [
                // --- Sent Invites section ---
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    "Sent Invites",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: sentInvitesRef.snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final invites = snapshot.data!.docs;
                    if (invites.isEmpty) {
                      return const ListTile(title: Text("No sent invites yet"));
                    }

                    return Column(
                      children: invites.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final recipientName = data['recipientName'] ?? data['recipientEmail'];
                        final status = data['status'];

                        return ListTile(
                          title: Text("To: $recipientName"),
                          subtitle: Text("Status: $status"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (status == "accepted")
                                ElevatedButton(
                                  onPressed: () =>
                                      _openTracking(doc.id, data['recipientEmail']),
                                  child: const Text("Open"),
                                ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteInvite(doc.id),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),

                const Divider(),

                // --- Received Invites section ---
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text(
                    "Received Invites",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: receivedInvitesRef.snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final invites = snapshot.data!.docs;
                    if (invites.isEmpty) {
                      return const ListTile(
                          title: Text("No received invites yet"));
                    }

                    return Column(
                      children: invites.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final senderName = data['senderName'] ?? data['senderEmail'];
                        final status = data['status'];

                        return ListTile(
                          title: Text("From: $senderName"),
                          subtitle: Text("Status: $status"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (status == "pending")
                                ElevatedButton(
                                  onPressed: () =>
                                      _acceptInvite(doc.id, data['senderEmail']),
                                  child: const Text("Accept"),
                                )
                              else if (status == "accepted")
                                ElevatedButton(
                                  onPressed: () =>
                                      _openTracking(doc.id, data['senderEmail']),
                                  child: const Text("Open"),
                                ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteInvite(doc.id),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
