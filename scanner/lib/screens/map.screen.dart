import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<dynamic> hubs = [];
  bool loading = true;

  final MapController _mapController = MapController();

  LatLng? currentLocation;

  @override
  void initState() {
    super.initState();
    fetchHubs();
    getCurrentLocation();
  }

  Future<void> getCurrentLocation() async {
    LocationPermission permission;

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return;
    }

    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    setState(() {
      currentLocation =
          LatLng(position.latitude, position.longitude);
    });

    _mapController.move(currentLocation!, 14);
  }

  Future<void> fetchHubs() async {
    const url =
        "https://gvksth6m-3000.inc1.devtunnels.ms/api/hub/hub-location";

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        setState(() {
          hubs = data["hubs"];
          loading = false;
        });
      } else {
        throw Exception("Failed to load hubs");
      }
    } catch (e) {
      debugPrint("Error fetching hubs: $e");
      setState(() => loading = false);
    }
  }

  List<Marker> buildHubMarkers() {
    return hubs.map((hub) {
      final LatLng position =
          LatLng(hub["latitude"], hub["longitude"]);

      return Marker(
        point: position,
        width: 120,
        height: 90,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                  )
                ],
              ),
              child: Text(
                hub["name"],
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Icon(
              Icons.location_on,
              color: Colors.redAccent,
              size: 40,
            ),
          ],
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    LatLng initialCenter =
        currentLocation ?? const LatLng(18.5204, 73.8567);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Cycle Hubs"),
        backgroundColor: Colors.blue,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: 13,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                  userAgentPackageName: "com.example.cycle_app",
                ),

                MarkerLayer(
                  markers: buildHubMarkers(),
                ),

                if (currentLocation != null)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: currentLocation!,
                        radius: 2000,
                        useRadiusInMeter: true,
                        color: Colors.blue.withOpacity(0.2),
                        borderColor: Colors.blue,
                        borderStrokeWidth: 3,
                      ),
                    ],
                  ),

                if (currentLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: currentLocation!,
                        width: 50,
                        height: 50,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
    );
  }
}
