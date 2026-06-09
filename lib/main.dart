import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'login_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await Supabase.initialize(
    url: 'https://uuopbmhctkuywaadisuu.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV1b3BibWhjdGt1eXdhYWRpc3V1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjE4OTE2MjAsImV4cCI6MjA3NzQ2NzYyMH0.S7VB5dxtiEgAzk8ZUT_GrSt-Agw8hNpF5qIUWt4WKl0',
  );
  runZonedGuarded(() {
    runApp(const MyApp());
  }, (error, stack) {
    print('Caught error: $error');
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Rider-Customer App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}
