import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class IdentityVerificationScreen extends StatefulWidget {
  final String userId;
  final String email;
  const IdentityVerificationScreen({
    super.key,
    required this.userId,
    required this.email,
  });

  @override
  State<IdentityVerificationScreen> createState() =>
      _IdentityVerificationScreenState();
}

class _IdentityVerificationScreenState
    extends State<IdentityVerificationScreen> {
  File? idImage;
  File? selfieImage;
  bool isUploading = false;
  bool isLoading = true;
  bool isVerified = false;

  final picker = ImagePicker();
  final supabase = Supabase.instance.client;

  // Controllers for form inputs
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _contactController = TextEditingController();
  final _birthdayController = TextEditingController();
  final _citizenshipController = TextEditingController();
  String _civilStatus = 'Single';

  @override
  void initState() {
    super.initState();
    _checkVerificationStatus();
  }

  Future<void> _checkVerificationStatus() async {
    try {
      final response = await supabase
          .from('identity_verifications')
          .select()
          .eq('user_id', widget.userId)
          .maybeSingle();

      if (response != null) {
        setState(() {
          isVerified = response['status'] == 'approved';
          if (isVerified) {
            // Pre-fill the form with existing data for viewing
            _fullNameController.text = response['full_name'] ?? '';
            _addressController.text = response['address'] ?? '';
            _contactController.text = response['contact_number'] ?? '';
            _birthdayController.text = response['birthday'] ?? '';
            _civilStatus = response['civil_status'] ?? 'Single';
            _citizenshipController.text = response['citizenship'] ?? '';
          }
        });
      }
    } catch (e) {
      debugPrint('Error fetching verification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to fetch verification status")),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> pickImage(bool isId) async {
    if (isVerified) return; // disable picking if verified

    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        if (isId) {
          idImage = File(picked.path);
        } else {
          selfieImage = File(picked.path);
        }
      });
    }
  }

  Future<void> uploadVerification() async {
    if (!_formKey.currentState!.validate()) return;

    if (idImage == null || selfieImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please upload both ID and selfie images.")),
      );
      return;
    }

    setState(() => isUploading = true);

    try {
      const bucket = 'identity_verifications';

      // Upload images
      final idPath = '${widget.userId}_id.jpg';
      final selfiePath = '${widget.userId}_selfie.jpg';

      await supabase.storage.from(bucket).upload(idPath, idImage!);
      await supabase.storage.from(bucket).upload(selfiePath, selfieImage!);

      final idUrl = supabase.storage.from(bucket).getPublicUrl(idPath);
      final selfieUrl = supabase.storage.from(bucket).getPublicUrl(selfiePath);

      // Save data to Supabase
      await supabase.from('identity_verifications').upsert({
        'user_id': widget.userId,
        'email': widget.email,
        'full_name': _fullNameController.text,
        'address': _addressController.text,
        'contact_number': _contactController.text,
        'birthday': _birthdayController.text,
        'civil_status': _civilStatus,
        'citizenship': _citizenshipController.text,
        'id_url': idUrl,
        'selfie_url': selfieUrl,
        'status': 'pending',
        'submitted_at': DateTime.now().toIso8601String(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Verification submitted successfully!")),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Upload failed: $e")),
      );
    } finally {
      setState(() => isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Identity Verification")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const Text(
                "Fill out your personal details and upload your Valid ID and Selfie for verification.",
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),

              if (isVerified)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Text(
                    "Your account has been verified!",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                ),

              const SizedBox(height: 20),

              // Full name
              TextFormField(
                controller: _fullNameController,
                enabled: !isVerified,
                decoration: const InputDecoration(
                    labelText: "Full Name", border: OutlineInputBorder()),
                validator: (value) =>
                value!.isEmpty ? "Full name is required" : null,
              ),
              const SizedBox(height: 10),

              // Address
              TextFormField(
                controller: _addressController,
                enabled: !isVerified,
                decoration: const InputDecoration(
                    labelText: "Address", border: OutlineInputBorder()),
                validator: (value) =>
                value!.isEmpty ? "Address is required" : null,
              ),
              const SizedBox(height: 10),

              // Contact number
              TextFormField(
                controller: _contactController,
                enabled: !isVerified,
                decoration: const InputDecoration(
                    labelText: "Contact Number", border: OutlineInputBorder()),
                validator: (value) =>
                value!.isEmpty ? "Contact number is required" : null,
              ),
              const SizedBox(height: 10),

              // Birthday
              TextFormField(
                controller: _birthdayController,
                enabled: !isVerified,
                decoration: const InputDecoration(
                    labelText: "Birthday (YYYY-MM-DD)",
                    border: OutlineInputBorder()),
                validator: (value) =>
                value!.isEmpty ? "Birthday is required" : null,
              ),
              const SizedBox(height: 10),

              // Civil status dropdown
              DropdownButtonFormField<String>(
                value: _civilStatus,
                items: const [
                  DropdownMenuItem(value: "Single", child: Text("Single")),
                  DropdownMenuItem(value: "Married", child: Text("Married")),
                ],
                onChanged: isVerified ? null : (value) => setState(() => _civilStatus = value!),
                decoration: const InputDecoration(
                    labelText: "Civil Status", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),

              // Citizenship
              TextFormField(
                controller: _citizenshipController,
                enabled: !isVerified,
                decoration: const InputDecoration(
                    labelText: "Citizenship", border: OutlineInputBorder()),
                validator: (value) =>
                value!.isEmpty ? "Citizenship is required" : null,
              ),
              const SizedBox(height: 20),

              // Upload boxes
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _imagePickerBox(idImage, "Valid ID", () => pickImage(true), isVerified),
                  _imagePickerBox(selfieImage, "Selfie", () => pickImage(false), isVerified),
                ],
              ),
              const SizedBox(height: 30),

              if (!isVerified)
                ElevatedButton.icon(
                  onPressed: isUploading ? null : uploadVerification,
                  icon: const Icon(Icons.upload),
                  label: isUploading
                      ? const Text("Uploading...")
                      : const Text("Submit for Verification"),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imagePickerBox(File? image, String label, VoidCallback onTap, bool disabled) {
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Column(
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(12),
              image: image != null
                  ? DecorationImage(image: FileImage(image), fit: BoxFit.cover)
                  : null,
            ),
            child: image == null
                ? Icon(Icons.camera_alt, size: 40, color: disabled ? Colors.grey : Colors.grey.shade600)
                : null,
          ),
          const SizedBox(height: 8),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: disabled ? Colors.grey : Colors.black87)),
        ],
      ),
    );
  }
}
