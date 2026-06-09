import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main_screen.dart';
import 'admin_verification_screen.dart';
import 'admin_dashboard.dart';
import 'admin_report_verification_screen.dart'; // ✅ REQUIRED

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with SingleTickerProviderStateMixin {
  final supabase = Supabase.instance.client;
  final user = FirebaseAuth.instance.currentUser;

  bool isLoading = true;
  bool isAdmin = false;

  late TabController _tabController;
  int pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    if (user == null) return;

    final response = await supabase
        .from('users')
        .select('role')
        .eq('email', user!.email!)
        .maybeSingle();

    if (response != null && response['role'] == 'admin') {
      setState(() => isAdmin = true);
      await _fetchPendingCount();
    } else {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => MainScreen(user: user!)),
        );
      }
    }

    setState(() => isLoading = false);
  }

  Future<void> _fetchPendingCount() async {
    final data = await supabase
        .from('identity_verifications')
        .select()
        .eq('status', 'pending');

    setState(() {
      pendingCount = data.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!isAdmin) {
      return const Scaffold(
        body: Center(child: Text('Access Denied')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        backgroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            const Tab(icon: Icon(Icons.dashboard), text: 'Users'),
            Tab(
              icon: const Icon(Icons.verified_user),
              text: 'ID Verifications ($pendingCount)',
            ),
            const Tab(
              icon: Icon(Icons.report),
              text: 'Reports',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          AdminDashboard(),
          AdminVerificationScreen(),
          AdminReportVerificationScreen(),
        ],
      ),
    );
  }
}
