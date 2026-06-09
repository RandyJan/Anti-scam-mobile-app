import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import 'main_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final supabase = supa.Supabase.instance.client;

  /// Sign in with Google
  Future<User?> _signInWithGoogle() async {
    try {
      await _googleSignIn.signOut(); // sign out previous session

      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;

      if (user != null) {
        // Check if user exists in Supabase
        final existingUser = await supabase
            .from('users')
            .select()
            .eq('email', user.email ?? '')
            .maybeSingle();

        if (existingUser == null) {
          // Insert new user with default role 'resident'
          await supabase.from('users').insert({
            'email': user.email,
            'role': 'resident',
            'is_blocked': false,
            'created_at': DateTime.now().toIso8601String(),
          });
        } else {
          // If user is blocked, prevent login
          final isBlocked = existingUser['is_blocked'] as bool? ?? false;
          if (isBlocked) {
            await _auth.signOut();
            await _googleSignIn.signOut();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    "Your account has been blocked. Contact the admin.",
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return null;
          }
        }
      }

      return user;
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 80, color: Colors.deepPurple),
                    const SizedBox(height: 20),
                    const Text(
                      "Welcome Back",
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Sign in with your Google account",
                      style: TextStyle(color: Colors.black54),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 30),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Colors.grey),
                        ),
                      ),
                      icon: Image.asset("lib/assets/google.png", height: 24),
                      label: const Text("Sign in with Google"),
                      onPressed: () async {
                        final user = await _signInWithGoogle();

                        if (user != null && mounted) {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MainScreen(user: user),
                            ),
                          );
                        } else {
                          debugPrint("Sign-in prevented or failed");
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
