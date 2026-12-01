import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lastmile_transport/Grouping_feature/ride_group_screen.dart';

class NearbyUsersPage extends StatefulWidget {
  final String destinationId;
  final String priorityGender;
  final double sourceLat;
  final double sourceLong;

  const NearbyUsersPage({
    super.key,
    required this.destinationId,
    required this.priorityGender,
    required this.sourceLat,
    required this.sourceLong,
  });

  @override
  State<NearbyUsersPage> createState() => _NearbyUsersPageState();
}

class _NearbyUsersPageState extends State<NearbyUsersPage> {
  final DatabaseReference dbRef = FirebaseDatabase.instance.ref();
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  // Subscriptions, cancelled in dispose
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<DatabaseEvent>? _usersSub;
  StreamSubscription<DatabaseEvent>? _incomingSub;
  final List<StreamSubscription<DatabaseEvent>> _requestStatusSubs = [];

  String? myId; // Firebase UID, key in users/, rideRequests/, rideGroups/
  double? myLat;
  double? myLng;

  // Drop-off coordinates, set in fetchDestinationAndNearbyLocations
  double? _destLat;
  double? _destLng;
  bool _tripSaved = false;

  final Set<String> validDestinationIds = {};

  // Each item: { "id": uid, "name": ..., "gender": ..., "distance": ... }
  List<Map<String, dynamic>> nearbyUsers = [];

  final Set<String> _shownRequestIds = {};
  bool hasNavigatedToGroup = false;

  // Only this user's node: users/{uid}. Null until the UID is known.
  DatabaseReference? get _myUserRef {
    final id = myId;
    if (id == null || id.isEmpty) return null;
    return dbRef.child("users").child(id);
  }

  @override
  void initState() {
    super.initState();
    initUser();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _usersSub?.cancel();
    _incomingSub?.cancel();
    for (final sub in _requestStatusSubs) {
      sub.cancel();
    }
    _myUserRef?.update({"isActive": false});
    super.dispose();
  }

  Future<void> initUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid.isEmpty) return;

    myId = user.uid;

    await fetchDestinationAndNearbyLocations();
    if (!mounted) return;

    await _saveTrip();
    await startLocationTracking();
    listenForNearbyUsers();
    listenForIncomingRequests();
  }

  // Saves this user's pickup and drop-off once. Uses the selected
  // locations, not GPS, so the fare can be calculated later.
  Future<void> _saveTrip() async {
    final ref = _myUserRef;
    if (ref == null || _tripSaved) return;
    if (_destLat == null || _destLng == null) return;

    try {
      await ref.update({
        "sourceLat": widget.sourceLat,
        "sourceLong": widget.sourceLong,
        "destLat": _destLat,
        "destLong": _destLng,
        "destinationId": widget.destinationId,
        "isActive": true,
      });
      _tripSaved = true;
    } catch (e) {
      debugPrint("Save trip failed: $e");
    }
  }

  // Finds all locations within 2 km of the chosen destination
  Future<void> fetchDestinationAndNearbyLocations() async {
    final destDoc =
        await firestore.collection("Locations").doc(widget.destinationId).get();
    final destData = destDoc.data();
    if (destData == null) return;

    final destLat = (destData["lat"] as num).toDouble();
    final destLng = (destData["long"] as num).toDouble();
    _destLat = destLat;
    _destLng = destLng;

    final allLocations = await firestore.collection("Locations").get();

    validDestinationIds.clear();
    for (final location in allLocations.docs) {
      final data = location.data();
      final lat = data["lat"];
      final lng = data["long"];
      if (lat is! num || lng is! num) continue;

      final distance = calculateDistance(
        destLat,
        destLng,
        lat.toDouble(),
        lng.toDouble(),
      );

      if (distance <= 2000) {
        validDestinationIds.add(location.id);
      }
    }
  }

  Future<void> startLocationTracking() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 5,
      ),
    ).listen((Position position) {
      myLat = position.latitude;
      myLng = position.longitude;

      final ref = _myUserRef;
      if (ref == null) return; // never write to users/ without a UID

      ref.update({
        "lat": myLat,
        "long": myLng,
        "destinationId": widget.destinationId,
        "isActive": true,
      });

      if (mounted) setState(() {});
    });
  }

  void listenForNearbyUsers() {
    _usersSub = dbRef.child("users").onValue.listen((event) {
      if (!mounted || myLat == null || myLng == null) return;

      final raw = event.snapshot.value;
      if (raw is! Map) return;

      final List<Map<String, dynamic>> tempList = [];

      raw.forEach((key, value) {
        if (key == myId || value is! Map) return;

        final user = Map<String, dynamic>.from(value);
        final lat = user["lat"];
        final lng = user["long"];

        if (user["isActive"] != true || lat is! num || lng is! num) return;
        if (!validDestinationIds.contains(user["destinationId"])) return;

        if (widget.priorityGender != "No Preference" &&
            user["gender"] != widget.priorityGender) {
          return;
        }

        final distance = calculateDistance(
          myLat!,
          myLng!,
          lat.toDouble(),
          lng.toDouble(),
        );

        if (distance <= 500) {
          tempList.add({
            "id": key.toString(),
            "name": (user["name"] ?? "Unknown").toString(),
            "gender": (user["gender"] ?? "-").toString(),
            "distance": distance.toStringAsFixed(0),
          });
        }
      });

      setState(() => nearbyUsers = tempList);
    });
  }

  Future<void> sendRideRequest(String receiverId) async {
    final senderId = myId;
    if (senderId == null) return;

    final requestId = dbRef.child("rideRequests").push().key!;

    await dbRef.child("rideRequests/$requestId").set({
      "from": senderId,
      "to": receiverId,
      "status": "pending",
      "createdAt": ServerValue.timestamp,
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Request Sent")),
    );

    _listenForRequestStatus(requestId);
  }

  // Sender waits until the receiver accepts and creates a group
  void _listenForRequestStatus(String requestId) {
    final sub = dbRef.child("rideRequests/$requestId").onValue.listen((event) {
      final raw = event.snapshot.value;
      if (raw is! Map) return;

      final groupId = raw["groupId"];
      if (raw["status"] == "accepted" && groupId != null) {
        _openGroup(groupId.toString());
      }
    });
    _requestStatusSubs.add(sub);
  }

  // Receiver gets incoming requests addressed to their UID
  void listenForIncomingRequests() {
    _incomingSub = dbRef
        .child("rideRequests")
        .orderByChild("to")
        .equalTo(myId)
        .onChildAdded
        .listen((event) async {
      final raw = event.snapshot.value;
      final requestId = event.snapshot.key;
      if (!mounted || requestId == null || raw is! Map) return;

      if (raw["status"] != "pending" || _shownRequestIds.contains(requestId)) {
        return;
      }

      _shownRequestIds.add(requestId);

      final senderId = raw["from"].toString();
      final senderName = await _getUserName(senderId);
      if (!mounted) return;

      _showRequestDialog(requestId, senderId, senderName);
    });
  }

  // Looks up a user's display name from users/{uid}/name
  Future<String> _getUserName(String uid) async {
    try {
      final snapshot = await dbRef.child("users/$uid/name").get();
      final value = snapshot.value;
      if (value is String && value.isNotEmpty) return value;
    } catch (_) {
      // Fall through to the default below
    }
    return "Unknown user";
  }

  void _showRequestDialog(
      String requestId, String senderId, String senderName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Ride Request"),
          content: Text("$senderName wants to share the ride"),
          actions: [
            TextButton(
              onPressed: () async {
                await dbRef
                    .child("rideRequests/$requestId")
                    .update({"status": "rejected"});
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text("Reject"),
            ),
            ElevatedButton(
              onPressed: () async {
                await dbRef
                    .child("rideRequests/$requestId")
                    .update({"status": "accepted"});

                // Create the group first, then close the dialog
                final groupId = await _createRideGroup(senderId, requestId);

                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (groupId != null) _openGroup(groupId);
              },
              child: const Text("Accept"),
            ),
          ],
        );
      },
    );
  }

  Future<String?> _createRideGroup(String otherUserId, String requestId) async {
    final currentId = myId;
    if (currentId == null) return null;

    final groupId = dbRef.child("rideGroups").push().key!;

    await dbRef.child("rideGroups/$groupId").set({
      "members": {
        currentId: true,
        otherUserId: true,
      },
      "createdAt": ServerValue.timestamp,
    });

    await dbRef.child("rideRequests/$requestId").update({"groupId": groupId});

    return groupId;
  }

  void _openGroup(String groupId) {
    if (!mounted || hasNavigatedToGroup) return;
    hasNavigatedToGroup = true;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RideGroupScreen(groupId: groupId),
      ),
    );
  }

  double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371000; // metres

    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) *
            cos(_degToRad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _degToRad(double deg) => deg * pi / 180;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Nearby Sharing Users",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: primary,
        elevation: 0,
      ),
      body: nearbyUsers.isEmpty
          ? Center(
              child: Text(
                "No matching users",
                style: TextStyle(
                  color: primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: nearbyUsers.length,
              itemBuilder: (context, index) {
                final user = nearbyUsers[index];

                return Container(
                  margin: const EdgeInsets.only(bottom: 15),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primary.withOpacity(0.2)),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: primary,
                        child: const Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user["name"],
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Gender: ${user["gender"]}",
                              style: const TextStyle(color: Colors.grey),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Distance: ${user["distance"]} m",
                              style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => sendRideRequest(user["id"]),
                        child: const Text(
                          "Request",
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}