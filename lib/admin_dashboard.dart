import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> users = [];
  List<Map<String, dynamic>> filteredUsers = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchUsers();
  }

  /// Fetch all users
  Future<void> fetchUsers() async {
    setState(() => isLoading = true);
    try {
      final response = await supabase
          .from('users')
          .select('id, email, role, created_at, is_blocked')
          .order('created_at', ascending: false);

      final fetchedUsers = List<Map<String, dynamic>>.from(response);

      setState(() {
        users = fetchedUsers;
        _applySearchFilter();
      });
    } catch (e) {
      debugPrint('Error fetching users: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching users: $e')),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  /// Apply search filter
  void _applySearchFilter() {
    if (searchQuery.isEmpty) {
      filteredUsers = users;
    } else {
      filteredUsers = users
          .where((u) =>
          (u['email'] as String).toLowerCase().contains(searchQuery.toLowerCase()))
          .toList();
    }
  }

  /// Update user role
  Future<void> updateRole(String userId, String newRole) async {
    try {
      await supabase.from('users').update({'role': newRole}).eq('id', userId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Role updated to $newRole')),
      );
      fetchUsers(); // refresh list
    } catch (e) {
      debugPrint('Error updating role: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update role: $e')),
      );
    }
  }

  /// Block or unblock a user
  Future<void> toggleBlock(String userId, bool currentStatus) async {
    try {
      await supabase
          .from('users')
          .update({'is_blocked': !currentStatus})
          .eq('id', userId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
            Text(currentStatus ? 'User unblocked' : 'User blocked')),
      );
      fetchUsers();
    } catch (e) {
      debugPrint('Error updating block status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update block status: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search users by email...',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              setState(() {
                searchQuery = value;
                _applySearchFilter();
              });
            },
          ),
        ),

        Expanded(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : filteredUsers.isEmpty
              ? const Center(child: Text('No users found.'))
              : RefreshIndicator(
            onRefresh: fetchUsers,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredUsers.length,
              itemBuilder: (context, index) {
                final user = filteredUsers[index];
                final isBlocked = user['is_blocked'] ?? false;

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    title: Text(
                      user['email'],
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isBlocked ? Colors.grey : Colors.black,
                      ),
                    ),
                    subtitle: Text('Role: ${user['role']}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButton<String>(
                          value: user['role'],
                          items: const [
                            DropdownMenuItem(
                                value: 'resident', child: Text('Resident')),
                            DropdownMenuItem(
                                value: 'staff', child: Text('Staff')),
                            DropdownMenuItem(
                                value: 'admin', child: Text('Admin')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              updateRole(user['id'], value);
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: Icon(
                            isBlocked ? Icons.lock_open : Icons.lock,
                            color: isBlocked ? Colors.green : Colors.red,
                          ),
                          tooltip: isBlocked ? 'Unblock user' : 'Block user',
                          onPressed: () =>
                              toggleBlock(user['id'], isBlocked),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
