import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import './real_time_sharing.dart';

class SharedRideSelectionPage extends StatefulWidget {
  const SharedRideSelectionPage({super.key});

  @override
  State<SharedRideSelectionPage> createState() =>
      _SharedRideSelectionPageState();
}

class _SharedRideSelectionPageState extends State<SharedRideSelectionPage> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropController = TextEditingController();

  String activeField = "pickup";
  String priorityGender = "No Preference";

  double? pickupLat;
  double? pickupLong;

  double? dropLat;
  double? dropLong;
  String? dropLocationId;

  @override
  void dispose() {
    pickupController.dispose();
    dropController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Shared Ride"),
        backgroundColor: Colors.black,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: pickupController,
                  decoration: const InputDecoration(
                    hintText: "Enter Source",
                    prefixIcon: Icon(Icons.my_location, color: Colors.green),
                  ),
                  onTap: () {
                    activeField = "pickup";
                  },
                  onChanged: (value) {
                    // Typing again invalidates the old pickup choice
                    pickupLat = null;
                    pickupLong = null;
                    setState(() {});
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dropController,
                  decoration: const InputDecoration(
                    hintText: "Enter Destination",
                    prefixIcon: Icon(Icons.location_on, color: Colors.red),
                  ),
                  onTap: () {
                    activeField = "drop";
                  },
                  onChanged: (value) {
                    dropLat = null;
                    dropLong = null;
                    dropLocationId = null;
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: priorityGender,
                  decoration: const InputDecoration(
                    labelText: "Priority Gender",
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: "No Preference", child: Text("No Preference")),
                    DropdownMenuItem(value: "Male", child: Text("Male Only")),
                    DropdownMenuItem(
                        value: "Female", child: Text("Female Only")),
                  ],
                  onChanged: (value) {
                    setState(() {
                      priorityGender = value!;
                    });
                  },
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: firestore.collection('Locations').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;

                final searchText = activeField == "pickup"
                    ? pickupController.text.toLowerCase()
                    : dropController.text.toLowerCase();

                final filteredDocs = docs.where((doc) {
                  final name = (doc['name'] ?? '').toString().toLowerCase();
                  return name.contains(searchText);
                }).toList();

                return ListView.builder(
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final doc = filteredDocs[index];
                    final data = doc.data() as Map<String, dynamic>;

                    return ListTile(
                      leading: const Icon(Icons.location_on),
                      title: Text(data['name'].toString()),
                      subtitle: Text(data['type'].toString()),
                      onTap: () {
                        final lat = (data['lat'] as num).toDouble();
                        final lng = (data['long'] as num).toDouble();

                        if (activeField == "pickup") {
                          pickupController.text = data['name'].toString();
                          pickupLat = lat;
                          pickupLong = lng;
                        } else {
                          dropController.text = data['name'].toString();
                          dropLat = lat;
                          dropLong = lng;
                          dropLocationId = doc.id;
                        }
                        setState(() {});
                      },
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                minimumSize: const Size(double.infinity, 50),
              ),
              onPressed: () {
                if (pickupLat == null || pickupLong == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Please select source")),
                  );
                  return;
                }

                if (dropLocationId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Please select destination")),
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => NearbyUsersPage(
                      destinationId: dropLocationId!,
                      priorityGender: priorityGender,
                      sourceLat: pickupLat!,
                      sourceLong: pickupLong!,
                    ),
                  ),
                );
              },
              child: const Text(
                "Find Sharing",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}