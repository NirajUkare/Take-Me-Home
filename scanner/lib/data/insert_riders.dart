import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';

class InsertRidersPage extends StatefulWidget {
  const InsertRidersPage({super.key});

  @override
  State<InsertRidersPage> createState() => _InsertRidersPageState();
}

class _InsertRidersPageState extends State<InsertRidersPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  Future<void> _insertRiders() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final String jsonString =
          await rootBundle.loadString('assets/riders.json');

      final Map<String, dynamic> jsonData = json.decode(jsonString);
      final List riders = jsonData['riders'];

      for (var rider in riders) {
        await _firestore.collection('Riders').add({
          'type': rider['type'],
          'name': rider['name'],
          'company': rider['company'], // ✅ Added company
          'lat': rider['lat'],
          'long': rider['long'],
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Riders inserted successfully!')),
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

  Future<void> _deleteAllRiders() async {
    final snapshot = await _firestore.collection('Riders').get();

    for (var doc in snapshot.docs) {
      await doc.reference.delete();
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All riders deleted')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Insert Riders")),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator()
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: _insertRiders,
                    child: const Text("Insert Riders into Firestore"),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    onPressed: _deleteAllRiders,
                    child: const Text("Delete All Riders"),
                  ),
                ],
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
    home: InsertRidersPage(),
  ));
}
