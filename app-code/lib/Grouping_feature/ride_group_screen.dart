import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:lastmile_transport/Grouping_feature/payment_shared_screen.dart';

class RideGroupScreen extends StatefulWidget {
  final String groupId;

  const RideGroupScreen({super.key, required this.groupId});

  @override
  State<RideGroupScreen> createState() => _RideGroupScreenState();
}

class _RideGroupScreenState extends State<RideGroupScreen> {
  // Number of members needed before booking starts
  static const int requiredMembers = 3;

  final dbRef = FirebaseDatabase.instance.ref();

  bool showPaymentButton = false;
  bool bookingStarted = false;

  void startBookingFlow() {
    if (bookingStarted) return;
    bookingStarted = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return const AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 20),
                Text(
                  "Booking your shared ride...",
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          );
        },
      );

      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop();
        setState(() => showPaymentButton = true);
      });
    });
  }

  // Reads name and gender for one UID from the users node
  Map<String, dynamic> _profileOf(dynamic users, String uid) {
    if (users is Map && users[uid] is Map) {
      return Map<String, dynamic>.from(users[uid] as Map);
    }
    return {};
  }

  // One row showing a person's name and gender
  Widget _personCard({
    required Color primary,
    required IconData icon,
    required String name,
    required String gender,
    Widget? trailing,
  }) {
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
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Gender: $gender",
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Ride Group",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: primary,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: dbRef.child("rideGroups/${widget.groupId}/members").onValue,
              builder: (context, memberSnap) {
                if (!memberSnap.hasData) {
                  return Center(
                    child: CircularProgressIndicator(color: primary),
                  );
                }

                final rawMembers = memberSnap.data!.snapshot.value;
                final members = rawMembers is Map
                    ? rawMembers.keys.map((k) => k.toString()).toList()
                    : <String>[];

                if (members.length >= requiredMembers && !bookingStarted) {
                  startBookingFlow();
                }

                // Second stream: all users, used for names, genders and nearby list
                return StreamBuilder<DatabaseEvent>(
                  stream: dbRef.child("users").onValue,
                  builder: (context, usersSnap) {
                    final users = usersSnap.data?.snapshot.value;

                    final memberCards = members.map((uid) {
                      final profile = _profileOf(users, uid);
                      return _personCard(
                        primary: primary,
                        icon: Icons.person,
                        name: (profile["name"] ?? "Unknown").toString(),
                        gender: (profile["gender"] ?? "-").toString(),
                      );
                    }).toList();

                    final nearbyCards = <Widget>[];
                    if (users is Map) {
                      users.forEach((key, value) {
                        final uid = key.toString();

                        // Skip existing members and inactive users
                        if (members.contains(uid)) return;
                        if (value is! Map || value["isActive"] != true) return;

                        final profile = Map<String, dynamic>.from(value);

                        nearbyCards.add(
                          _personCard(
                            primary: primary,
                            icon: Icons.person_add,
                            name: (profile["name"] ?? "Unknown").toString(),
                            gender: (profile["gender"] ?? "-").toString(),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                              ),
                              onPressed: () {
                                dbRef
                                    .child(
                                      "rideGroups/${widget.groupId}/members/$uid",
                                    )
                                    .set(true);
                              },
                              child: const Text(
                                "Add",
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        );
                      });
                    }

                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text(
                          "Group Members",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 15),

                        if (members.isEmpty)
                          const Text("No members")
                        else
                          ...memberCards,

                        const SizedBox(height: 20),
                        Divider(color: primary.withOpacity(0.3)),
                        const SizedBox(height: 20),

                        const Text(
                          "Nearby Users",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 15),

                        if (nearbyCards.isEmpty)
                          const Text("No other active users nearby")
                        else
                          ...nearbyCards,
                      ],
                    );
                  },
                );
              },
            ),
          ),

          Container(
            padding: const EdgeInsets.all(16),
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        PaymentScreen(groupId: widget.groupId),
                  ),
                );
              },
              child: Text(
                showPaymentButton
                    ? "Continue to Payment"
                    : "Continue to Ride",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}