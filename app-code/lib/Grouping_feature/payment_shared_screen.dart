import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

class PaymentScreen extends StatefulWidget {
  final String groupId;

  const PaymentScreen({super.key, required this.groupId});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _MemberFare {
  final String uid;
  final String name;
  final String gender;
  final double? distanceKm; // null if pickup or drop-off is missing
  final double? fare;

  const _MemberFare({
    required this.uid,
    required this.name,
    required this.gender,
    required this.distanceKm,
    required this.fare,
  });
}

class _PaymentScreenState extends State<PaymentScreen> {
  // Fare rules. Change these to match your pricing.
  static const double baseFare = 20; // ₹ per person
  static const double perKmRate = 8; // ₹ per km

  bool _loading = true;
  String? _error;
  List<_MemberFare> _fares = [];

  String? get _myId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _loadFares();
  }

  Future<void> _loadFares() async {
    try {
      final db = FirebaseDatabase.instance.ref();

      final membersSnap = await db.child("rideGroups/${widget.groupId}/members").get();
      final usersSnap = await db.child("users").get();

      final membersRaw = membersSnap.value;
      final usersRaw = usersSnap.value;

      if (membersRaw is! Map) {
        throw Exception("No members found for this ride");
      }

      final List<_MemberFare> result = [];

      for (final key in membersRaw.keys) {
        final uid = key.toString();

        final profile = (usersRaw is Map && usersRaw[uid] is Map)
            ? Map<String, dynamic>.from(usersRaw[uid] as Map)
            : <String, dynamic>{};

        final distanceKm = _tripDistanceKm(profile);
        final fare = distanceKm == null ? null : _fareFor(distanceKm);

        result.add(_MemberFare(
          uid: uid,
          name: (profile["name"] ?? "Unknown").toString(),
          gender: (profile["gender"] ?? "-").toString(),
          distanceKm: distanceKm,
          fare: fare,
        ));
      }

      // Show the current user first
      result.sort((a, b) {
        if (a.uid == _myId) return -1;
        if (b.uid == _myId) return 1;
        return a.name.compareTo(b.name);
      });

      if (!mounted) return;
      setState(() {
        _fares = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "Could not load fare details: $e";
        _loading = false;
      });
    }
  }

  // Distance from this user's pickup to their drop-off, in km
  double? _tripDistanceKm(Map<String, dynamic> profile) {
    final sLat = _toDouble(profile["sourceLat"]);
    final sLng = _toDouble(profile["sourceLong"]);
    final dLat = _toDouble(profile["destLat"]);
    final dLng = _toDouble(profile["destLong"]);

    if (sLat == null || sLng == null || dLat == null || dLng == null) {
      return null;
    }
    return _haversineKm(sLat, sLng, dLat, dLng);
  }

  double _fareFor(double distanceKm) {
    return baseFare + perKmRate * distanceKm;
  }

  double get _total {
    return _fares.fold<double>(0, (sum, m) => sum + (m.fare ?? 0));
  }

  double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return null;
  }

  double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadiusKm = 6371;

    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Payment",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: primary,
      ),
      body: _buildBody(primary),
    );
  }

  Widget _buildBody(Color primary) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Fare Split",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            "Base ₹${baseFare.toStringAsFixed(0)} + ₹${perKmRate.toStringAsFixed(0)}/km, "
            "based on each person's own trip",
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),

          Expanded(
            child: ListView.builder(
              itemCount: _fares.length,
              itemBuilder: (context, index) {
                final m = _fares[index];
                final isMe = m.uid == _myId;

                return _memberCard(primary, m, isMe);
              },
            ),
          ),

          const Divider(height: 30),

          _totalRow("Total Payable", "₹${_total.toStringAsFixed(0)}"),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Payment Successful")),
                );
              },
              child: const Text(
                "Pay Now",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberCard(Color primary, _MemberFare m, bool isMe) {
    final hasTrip = m.fare != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: primary,
            child: const Icon(Icons.person, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? "${m.name} (You)" : m.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Gender: ${m.gender}",
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 2),
                Text(
                  hasTrip
                      ? "Distance: ${m.distanceKm!.toStringAsFixed(2)} km"
                      : "Trip details not available",
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            hasTrip ? "₹${m.fare!.toStringAsFixed(0)}" : "-",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}