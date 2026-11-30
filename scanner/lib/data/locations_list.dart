import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';

class LocationsListPage extends StatelessWidget {
  const LocationsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final FirebaseFirestore firestore = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text("Locations")),
      body: StreamBuilder<QuerySnapshot>(
        stream: firestore.collection('Locations').orderBy('name').snapshots(),
        builder: (context, snapshot) {
          // 🔄 Loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // ❌ Error
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          // 📭 Empty
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No locations found"));
          }

          final locations = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: locations.length,
            itemBuilder: (context, index) {
              final data = locations[index].data() as Map<String, dynamic>;

              return LocationCard(
                name: data['name'] ?? 'Unknown',
                type: data['type'] ?? 'Unknown',
                lat: data['lat']?.toString() ?? '-',
                long: data['long']?.toString() ?? '-',
              );
            },
          );
        },
      ),
    );
  }
}

class LocationCard extends StatelessWidget {
  final String name;
  final String type;
  final String lat;
  final String long;

  const LocationCard({
    super.key,
    required this.name,
    required this.type,
    required this.lat,
    required this.long,
  });

  IconData getIcon() {
    switch (type) {
      case "public_transport_stop":
        return Icons.directions_bus;
      case "railway_station":
        return Icons.train;
      case "metro_station":
        return Icons.subway;
      default:
        return Icons.location_on;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.black,
          child: Icon(getIcon(), color: Colors.white),
        ),
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text("Type: $type\nLat: $lat, Long: $long"),
        isThreeLine: true,
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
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
    home: LocationsListPage(),
  ));
}
