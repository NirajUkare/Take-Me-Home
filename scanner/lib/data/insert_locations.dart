import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // For rootBundle
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';

class InsertLocationsPage extends StatefulWidget {
  const InsertLocationsPage({super.key});

  @override
  State<InsertLocationsPage> createState() => _InsertLocationsPageState();
}

class _InsertLocationsPageState extends State<InsertLocationsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  Future<void> _insertLocations() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Load JSON from assets
      final String jsonString = await rootBundle.loadString('assets/locations.json');
      final Map<String, dynamic> jsonData = json.decode(jsonString);

      final List locations = jsonData['locations'];

      for (var loc in locations) {
        await _firestore.collection('Locations').add({
          'type': loc['type'],
          'name': loc['name'],
          'lat': loc['lat'],
          'long': loc['long'],
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Locations inserted successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Insert Locations")),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : ElevatedButton(
                onPressed: _insertLocations,
                child: const Text("Insert Locations into Firestore"),
              ),
      ),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: InsertLocationsPage(),
  ));
}
