import 'package:flutter/material.dart';
import './widgets/app_drawer.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // make sure this file exists

void main() async {
  WidgetsFlutterBinding.ensureInitialized(); // Required for async in main
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Dashboard"),
      ),
      drawer: const AppDrawer(),
      body: const Center(
        child: Text(
          "Welcome to ManyMore App",
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
