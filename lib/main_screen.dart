import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'invite_screen.dart';
import 'invite_list_screen.dart';
import 'identity_verification_screen.dart';
import 'admin_home_screen.dart';


class MainScreen extends StatefulWidget {
  final fb.User user;
  const MainScreen({super.key, required this.user});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final supabase = Supabase.instance.client;

  bool isAdmin = false;
  bool isLoadingRole = true;
  bool isVerified = false; // <- new variable

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _checkUserRole();
    _checkUserVerification(); // <- fetch verification status
  }

  Future<void> _checkUserRole() async {
    try {
      final userEmail = widget.user.email;
      if (userEmail == null) return;

      final response = await supabase
          .from('users')
          .select('role')
          .eq('email', userEmail)
          .maybeSingle();

      if (response != null && response['role'] == 'admin') {
        setState(() {
          isAdmin = true;
        });
      }
    } catch (e) {
      debugPrint('Error checking role: $e');
    } finally {
      setState(() {
        isLoadingRole = false;
      });
    }
  }

  Future<void> _checkUserVerification() async {
    try {
      final response = await supabase
          .from('identity_verifications')
          .select('status')
          .eq('user_id', widget.user.uid)
          .maybeSingle();

      if (response != null && response['status'] == 'approved') {
        setState(() {
          isVerified = true;
        });
      }
    } catch (e) {
      debugPrint('Error checking verification: $e');
    }
  }

  Future<void> _logout() async {
    await fb.FirebaseAuth.instance.signOut();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 2,
        title: const Text("Dashboard"),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Profile Card
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                elevation: 5,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundImage: widget.user.photoURL != null
                            ? NetworkImage(widget.user.photoURL!)
                            : null,
                        child: widget.user.photoURL == null
                            ? const Icon(Icons.person, size: 40)
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                // Name with ellipsis
                                Flexible(
                                  child: Text(
                                    widget.user.displayName ?? "No Name",
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isVerified) ...[
                                  const SizedBox(width: 6),
                                  Icon(Icons.verified, color: Colors.green.shade700, size: 22),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.user.email ?? "No Email",
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black54,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),

                    ],
                  ),
                ),
              ),
            ),

            // Admin Button (only for admins)
            if (isLoadingRole)
              const CircularProgressIndicator()
            else if (isAdmin)
              ElevatedButton.icon(
                icon: const Icon(Icons.admin_panel_settings),
                label: const Text("Go to Admin Dashboard"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[900],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AdminHomeScreen(),
                    ),
                  );
                },
              ),

            // Identity Verification Button
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => IdentityVerificationScreen(
                      userId: widget.user.uid,
                      email: widget.user.email ?? '',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.verified_user),
              label: Text(isVerified ? "Verified" : "Verify Your Identity"),
              style: ElevatedButton.styleFrom(
                backgroundColor: isVerified ? Colors.green : Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),

            // Tab Bar
            TabBar(
              controller: _tabController,
              labelColor: Colors.deepPurple,
              unselectedLabelColor: Colors.black54,
              indicatorColor: Colors.deepPurple,
              tabs: const [
                Tab(icon: Icon(Icons.send), text: "Send Invite"),
                Tab(icon: Icon(Icons.inbox), text: "Incoming Invites"),
              ],
            ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  InviteScreen(userEmail: widget.user.email ?? ""),
                  InviteListScreen(email: widget.user.email ?? ""),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
