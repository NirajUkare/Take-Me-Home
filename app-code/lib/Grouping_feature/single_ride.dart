import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:lastmile_transport/Grouping_feature/vehicle_recommendation_screen.dart';
import '../../firebase_options.dart';
import '../utlis/meter_price.dart';

// ============================================================
// PLACE MODEL + FIRESTORE LOCATION SEARCH
// ============================================================

class OrsPlace {
  final String id;
  final String name;
  final String label;
  final double lat;
  final double lon;

  const OrsPlace({
    required this.id,
    required this.name,
    required this.label,
    required this.lat,
    required this.lon,
  });
}

class OrsGeocodingService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cache the Locations collection so it is downloaded only once per app run.
  static Future<List<OrsPlace>>? _locationsFuture;

  static Future<List<OrsPlace>> _loadLocations() {
    _locationsFuture ??= _fetchLocations();
    return _locationsFuture!;
  }

  static Future<List<OrsPlace>> _fetchLocations() async {
    final snapshot = await _firestore.collection('Locations').get();

    final places = <OrsPlace>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();

      final name = (data['name'] ?? '').toString().trim();
      final latValue = data['lat'];
      final lonValue = data['long'] ?? data['lon'];

      if (name.isEmpty || latValue is! num || lonValue is! num) {
        continue;
      }

      final type = (data['type'] ?? '').toString().trim();

      places.add(
        OrsPlace(
          id: doc.id,
          name: name,
          label: type.isEmpty ? name : type.replaceAll('_', ' '),
          lat: latValue.toDouble(),
          lon: lonValue.toDouble(),
        ),
      );
    }

    return places;
  }

  /// Case-insensitive spelling search against the Firestore Locations data.
  /// Prefix matches are shown before partial-name matches.
  static Future<List<OrsPlace>> search(String text) async {
    final query = text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (query.length < 3) return [];

    final locations = await _loadLocations();

    final matches = locations.where((place) {
      return place.name.toLowerCase().contains(query);
    }).toList();

    matches.sort((a, b) {
      final aName = a.name.toLowerCase();
      final bName = b.name.toLowerCase();

      final aStartsWith = aName.startsWith(query);
      final bStartsWith = bName.startsWith(query);

      if (aStartsWith != bStartsWith) {
        return aStartsWith ? -1 : 1;
      }

      return aName.compareTo(bName);
    });

    return matches.take(10).toList();
  }

  /// Call this if locations are added/updated and you want to reload the cache.
  static void clearCache() {
    _locationsFuture = null;
  }
}

// ============================================================
// MAIN
// ============================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: LocationSelectionScreen(),
  ));
}

// ============================================================
// LOCATION SELECTION
// ============================================================

class LocationSelectionScreen extends StatefulWidget {
  const LocationSelectionScreen({super.key});

  @override
  State<LocationSelectionScreen> createState() =>
      _LocationSelectionScreenState();
}

class _LocationSelectionScreenState extends State<LocationSelectionScreen> {
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropController = TextEditingController();

  String activeField = "pickup";

  OrsPlace? pickup;
  OrsPlace? drop;

  List<OrsPlace> results = [];
  bool isSearching = false;
  String? searchError;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    pickupController.dispose();
    dropController.dispose();
    super.dispose();
  }

  TextEditingController get _activeController =>
      activeField == "pickup" ? pickupController : dropController;

  void _onTextChanged(String field, String value) {
    setState(() {
      activeField = field;
      // Typing again means the old selection is no longer valid
      if (field == "pickup") {
        pickup = null;
      } else {
        drop = null;
      }
    });

    // Wait for the user to stop typing before searching
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(value));
  }

  Future<void> _search(String text) async {
    if (text.trim().length < 3) {
      setState(() {
        results = [];
        searchError = null;
        isSearching = false;
      });
      return;
    }

    setState(() {
      isSearching = true;
      searchError = null;
    });

    try {
      final found = await OrsGeocodingService.search(text);

      // Ignore late responses if the text has changed since this request
      if (!mounted || text != _activeController.text) return;

      setState(() {
        results = found;
        isSearching = false;
      });
    } catch (e) {
      debugPrint("Location search error: $e");
      if (!mounted) return;
      setState(() {
        results = [];
        isSearching = false;
        searchError = "Search failed: $e";
      });
    }
  }

  void _selectPlace(OrsPlace place) {
    setState(() {
      if (activeField == "pickup") {
        pickupController.text = place.name;
        pickup = place;
      } else {
        dropController.text = place.name;
        drop = place;
      }
      results = [];
    });
  }

  Widget _buildResults() {
    if (isSearching) {
      return const Center(child: CircularProgressIndicator());
    }

    if (searchError != null) {
      return Center(child: Text(searchError!));
    }

    if (_activeController.text.trim().length < 3) {
      return const Center(child: Text("Type at least 3 letters to search"));
    }

    if (results.isEmpty) {
      return const Center(child: Text("No matching locations"));
    }

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final place = results[index];
        return ListTile(
          leading: const Icon(Icons.location_on),
          title: Text(place.name),
          subtitle: Text(place.label),
          onTap: () => _selectPlace(place),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Select Locations")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: pickupController,
                  decoration: const InputDecoration(
                    hintText: "Enter Pickup Location",
                    prefixIcon: Icon(Icons.my_location, color: Colors.green),
                  ),
                  onTap: () => setState(() => activeField = "pickup"),
                  onChanged: (value) => _onTextChanged("pickup", value),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dropController,
                  decoration: const InputDecoration(
                    hintText: "Enter Destination",
                    prefixIcon: Icon(Icons.location_on, color: Colors.red),
                  ),
                  onTap: () => setState(() => activeField = "drop"),
                  onChanged: (value) => _onTextChanged("drop", value),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(child: _buildResults()),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                minimumSize: const Size(double.infinity, 50),
              ),
              onPressed: () {
                if (pickup != null && drop != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RidersPage(
                        pickupLat: pickup!.lat,
                        pickupLong: pickup!.lon,
                        dropLat: drop!.lat,
                        dropLong: drop!.lon,
                      ),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Please select both Pickup and Drop locations!",
                      ),
                    ),
                  );
                }
              },
              child: const Text(
                "Confirm",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RIDERS PAGE
// ============================================================

class RidersPage extends StatelessWidget {
  // Search radius for nearby riders, in kilometres
  static const double searchRadiusKm = 2.0;

  final double pickupLat;
  final double pickupLong;
  final double dropLat;
  final double dropLong;

  const RidersPage({
    super.key,
    required this.pickupLat,
    required this.pickupLong,
    required this.dropLat,
    required this.dropLong,
  });

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371;

    double dLat = (lat2 - lat1) * (pi / 180);
    double dLon = (lon2 - lon1) * (pi / 180);

    double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * (pi / 180)) *
            cos(lat2 * (pi / 180)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  int calculatePlatformPrice(double distanceKm, String type) {
    if (type == "rickshaw") {
      return (20 + (distanceKm * 12)).round();
    } else if (type == "cab") {
      return (35 + (distanceKm * 16)).round();
    } else {
      return (15 + (distanceKm * 8)).round();
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;

    final double tripDistanceKm =
        calculateDistance(pickupLat, pickupLong, dropLat, dropLong);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Choose a Ride"),
        backgroundColor: Colors.black,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: firestore.collection('Riders').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          final nearbyRiders = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;

            final double riderLat = data['lat'];
            final double riderLong = data['long'];

            final double distanceToDriver =
                calculateDistance(pickupLat, pickupLong, riderLat, riderLong);

            return distanceToDriver <= searchRadiusKm;
          }).toList();

          if (nearbyRiders.isEmpty) {
            return Center(
              child: Text(
                "No riders within ${searchRadiusKm.toStringAsFixed(0)} km",
              ),
            );
          }

          final List<Map<String, dynamic>> vehicleList =
              nearbyRiders.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return {
              ...data,
              "pickupLat": pickupLat,
              "pickupLong": pickupLong,
            };
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VehicleRecommendationScreen(
                          vehicles: vehicleList,
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    "Get Optimization",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: nearbyRiders.length,
                  itemBuilder: (context, index) {
                    final data =
                        nearbyRiders[index].data() as Map<String, dynamic>;

                    final double riderLat = data['lat'];
                    final double riderLong = data['long'];

                    final double driverDistanceFromUserKm =
                        calculateDistance(pickupLat, pickupLong, riderLat, riderLong);
                    final double distanceMeters = driverDistanceFromUserKm * 1000;

                    final bool isBike = data['type'] == "bike";
                    final bool isAuto = data['type'] == "rickshaw";

                    final int meterPrice = PuneFareCalculator.calculateFare(
                      distance: tripDistanceKm,
                      isAuto: isAuto,
                    );

                    final int platformPrice =
                        calculatePlatformPrice(tripDistanceKm, data['type']);

                    final bool isMeterCheaper = meterPrice < platformPrice;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.shade300,
                            blurRadius: 6,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.black,
                            child: Icon(
                              data['type'] == "cab"
                                  ? Icons.local_taxi
                                  : isBike
                                      ? Icons.motorcycle
                                      : Icons.electric_rickshaw,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  data['name'],
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "${data['company']} • ${distanceMeters.toStringAsFixed(0)} m away",
                                  style: const TextStyle(color: Colors.grey),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (!isBike) ...[
                                      Text(
                                        "Meter: ₹$meterPrice",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isMeterCheaper
                                              ? Colors.green
                                              : const Color.fromARGB(
                                                  255, 43, 17, 17),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Text(
                                      isBike
                                          ? "Fare: ₹$platformPrice"
                                          : "Platform: ₹$platformPrice",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}