import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:manymore/screens/QRCheckinScreen.dart';
import 'package:manymore/screens/bookingScreen.dart';
import 'package:manymore/screens/map.screen.dart';
// ✅ NEW IMPORT

class SmartHubScreen extends StatefulWidget {
  const SmartHubScreen({super.key});

  @override
  State<SmartHubScreen> createState() => _SmartHubScreenState();
}

class _SmartHubScreenState extends State<SmartHubScreen> {
  List hubs = [];
  List cycles = [];

  bool isLoading = true;
  bool loadingCycles = false;

  String? selectedSource;
  String? selectedDestination;

  @override
  void initState() {
    super.initState();
    fetchHubs();
  }

  /// ✅ Fetch all hubs
  Future<void> fetchHubs() async {
    try {
      final response = await http.get(
        Uri.parse("https://gvksth6m-3000.inc1.devtunnels.ms/api/hub/get-hub"),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          hubs = data["data"];
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() => isLoading = false);
      debugPrint(e.toString());
    }
  }

  /// ✅ Fetch cycles of selected hub
  Future<void> fetchCycles(String hubId) async {
    setState(() {
      loadingCycles = true;
      cycles = [];
    });

    try {
      final response = await http.get(
        Uri.parse(
          "https://gvksth6m-3000.inc1.devtunnels.ms/api/hub/cycle/$hubId",
        ),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          cycles = data["data"];
          loadingCycles = false;
        });
      }
    } catch (e) {
      setState(() => loadingCycles = false);
      debugPrint(e.toString());
    }
  }

  /// ✅ Validate & fetch cycles
  void _bookRide() {
    if (selectedSource == null || selectedDestination == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please select both hubs")));
      return;
    }

    if (selectedSource == selectedDestination) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Pickup and Drop hub cannot be same")),
      );
      return;
    }

    fetchCycles(selectedSource!);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],

      /// ✅ UPDATED APPBAR WITH MAP ICON
      appBar: AppBar(
        title: const Text("Smart Cycle Booking"),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.map),
            tooltip: "View Map",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MapScreen()),
              );
            },
          ),
        ],
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  /// SOURCE HUB
                  _hubDropdown(
                    label: "Select Pickup Hub",
                    value: selectedSource,
                    onChanged: (value) {
                      setState(() => selectedSource = value);
                    },
                  ),

                  const SizedBox(height: 20),

                  /// DESTINATION HUB
                  _hubDropdown(
                    label: "Select Drop Hub",
                    value: selectedDestination,
                    onChanged: (value) {
                      setState(() => selectedDestination = value);
                    },
                  ),

                  const SizedBox(height: 20),

                  /// FIND CYCLES BUTTON
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _bookRide,
                      child: const Text("Find Available Cycles"),
                    ),
                  ),

                  const SizedBox(height: 20),

                  /// 🔄 Loading cycles
                  if (loadingCycles) const CircularProgressIndicator(),

                  /// 🚲 Cycle Cards
                  if (cycles.isNotEmpty) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Available Cycles",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(child: _cycleList()),
                  ],
                ],
              ),
            ),
    );
  }

  /// HUB DROPDOWN
  Widget _hubDropdown({
    required String label,
    required String? value,
    required Function(String?) onChanged,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: DropdownButtonFormField<String>(
          value: value,
          decoration: InputDecoration(
            labelText: label,
            border: InputBorder.none,
          ),
          items: hubs.map<DropdownMenuItem<String>>((hub) {
            return DropdownMenuItem<String>(
              value: hub["_id"],
              child: Text(hub["name"]),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  /// 🚲 Cycle List
  Widget _cycleList() {
    return ListView.builder(
      itemCount: cycles.length,
      itemBuilder: (context, index) {
        final cycle = cycles[index];

        return Card(
          elevation: 3,
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ListTile(
            leading: const Icon(Icons.pedal_bike, color: Colors.blue),
            title: Text("Cycle: ${cycle["cycleNumber"]}"),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Battery: ${cycle["batteryLevel"]}%"),
                Text("Status: ${cycle["status"]}"),
              ],
            ),
            trailing: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BikeBookingPage(
                      cycleId: cycle["_id"],
                      destinationHubId: selectedDestination!,
                    ),
                  ),
                );
              },
              child: const Text("Book"),
            ),
          ),
        );
      },
    );
  }
}
