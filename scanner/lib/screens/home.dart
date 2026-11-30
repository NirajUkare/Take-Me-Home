import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  DatabaseReference? _userRef;
  Timer? _timer;
  Position? _lastPosition;

  @override
  void initState() {
    super.initState();
    _initUserRefAndStartUpdates();
  }

  Future<void> _initUserRefAndStartUpdates() async {
    final user = _auth.currentUser;
    String phone = user?.phoneNumber ?? '';
    String documentId = phone.replaceAll('+', '').replaceAll(' ', '');
    if (documentId.isEmpty) {
      // fallback to uid if phone not available
      documentId = user?.uid ?? 'unknown_user';
    }

    _userRef = _database.ref('users/$documentId');

    // mark active immediately
    await _userRef?.update({'isActive': true});

    await _ensurePermission();
    _startLocationUpdates();
  }

  Future<void> _ensurePermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever || permission == LocationPermission.denied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied')),
        );
      }
    }
  }

  void _startLocationUpdates() {
    _timer = Timer.periodic(const Duration(minutes: 2), (_) async {
      try {
        final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        _lastPosition = position;
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        await _userRef?.update({
          'isActive': true,
          'lat': position.latitude,
          'long': position.longitude,
          'timestamp': timestamp,
        });
        if (mounted) setState(() {});
      } catch (e) {
        // ignore location errors silently or show once
      }
    });
  }

  Future<void> _stopAndSignOut() async {
    _timer?.cancel();
    try {
      await _userRef?.update({'isActive': false});
    } catch (_) {}
    await _auth.signOut();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Page'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await _stopAndSignOut();
              if (mounted) Navigator.pop(context);
            },
          )
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Welcome ${user?.phoneNumber ?? ''}', style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 12),
            if (_lastPosition != null)
              Text('Lat: ${_lastPosition!.latitude.toStringAsFixed(6)}  Long: ${_lastPosition!.longitude.toStringAsFixed(6)}'),
            const SizedBox(height: 8),
            Text('Updating every 2 minutes', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
