import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class AdminVerificationScreen extends StatefulWidget {
  const AdminVerificationScreen({super.key});

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> verifications = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchVerifications();
  }

  Future<void> fetchVerifications() async {
    setState(() => isLoading = true);
    final response = await supabase
        .from('identity_verifications')
        .select()
        .order('submitted_at', ascending: false);
    setState(() {
      verifications = List<Map<String, dynamic>>.from(response);
      isLoading = false;
    });
  }

  Future<void> updateStatus(String id, String status) async {
    try {
      await supabase
          .from('identity_verifications')
          .update({'status': status})
          .eq('id', id);

      await fetchVerifications();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification marked as $status')),
      );
    } catch (e) {
      debugPrint('Error updating status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF7F8FC),
      child: isLoading
          ? const Center(child: CircularProgressIndicator())
          : verifications.isEmpty
          ? const Center(child: Text("No pending verifications."))
          : RefreshIndicator(
        onRefresh: fetchVerifications,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: verifications.length,
          itemBuilder: (context, index) {
            final item = verifications[index];
            return _buildVerificationCard(item);
          },
        ),
      ),
    );
  }

  Widget _buildVerificationCard(Map<String, dynamic> item) {
    final submittedAt = item['submitted_at'] != null
        ? DateFormat('MMM d, yyyy – h:mm a')
        .format(DateTime.parse(item['submitted_at']))
        : 'Unknown date';

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 20),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item['full_name'] ?? 'Unnamed User',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Chip(
                  label: Text(
                    item['status'] ?? 'pending',
                    style: const TextStyle(color: Colors.white),
                  ),
                  backgroundColor: item['status'] == 'approved'
                      ? Colors.green
                      : item['status'] == 'rejected'
                      ? Colors.red
                      : Colors.orange,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(item['email'] ?? '',
                style: const TextStyle(color: Colors.grey)),

            const Divider(height: 20, thickness: 1),

            // Details section
            _buildDetailRow("Address", item['address']),
            _buildDetailRow("Contact Number", item['contact_number']),
            _buildDetailRow("Birthday", item['birthday']),
            _buildDetailRow("Civil Status", item['civil_status']),
            _buildDetailRow("Citizenship", item['citizenship']),
            _buildDetailRow("Submitted At", submittedAt),

            const SizedBox(height: 12),

            // Images
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _imagePreview(item['id_url'], "Valid ID"),
                _imagePreview(item['selfie_url'], "Selfie"),
              ],
            ),

            const SizedBox(height: 16),

            // Buttons
            // Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: item['status'] == 'approved'
                  ? [
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    "Verified Account",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                        fontSize: 16),
                  ),
                ),
              ]
                  : [
                TextButton.icon(
                  onPressed: item['status'] == 'pending'
                      ? () => updateStatus(item['id'], 'approved')
                      : null,
                  icon: const Icon(Icons.check, color: Colors.green),
                  label: const Text("Approve"),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: item['status'] == 'pending'
                      ? () => updateStatus(item['id'], 'rejected')
                      : null,
                  icon: const Icon(Icons.close, color: Colors.red),
                  label: const Text("Reject"),
                ),
              ],
            ),

          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
              flex: 2,
              child: Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.black54))),
          Expanded(
              flex: 3,
              child: Text(value ?? '-',
                  style: const TextStyle(color: Colors.black87))),
        ],
      ),
    );
  }

  Widget _imagePreview(String? url, String label) {
    return Column(
      children: [
        GestureDetector(
          onTap: url != null
              ? () {
            showDialog(
              context: context,
              builder: (context) {
                return Dialog(
                  backgroundColor: Colors.black,
                  insetPadding: const EdgeInsets.all(10),
                  child: Stack(
                    children: [
                      InteractiveViewer(
                        child: Center(
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: IconButton(
                          icon: const Icon(Icons.close,
                              color: Colors.white, size: 28),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }
              : null,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(10),
              image: url != null
                  ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover)
                  : null,
            ),
            child: url == null
                ? const Icon(Icons.image_not_supported, color: Colors.grey)
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.black87)),
      ],
    );
  }
}
