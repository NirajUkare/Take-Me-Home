import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:manymore/screens/app_drawers_screen/payment_screen.dart';

class BikeBookingPage extends StatefulWidget {
  final String cycleId;
  final String destinationHubId;

  const BikeBookingPage({
    super.key,
    required this.cycleId,
    required this.destinationHubId,
  });

  @override
  State<BikeBookingPage> createState() => _BikeBookingPageState();
}

class _BikeBookingPageState extends State<BikeBookingPage> {
  bool isLoading = true;
  String error = '';
  Map<String, dynamic>? bikeData;

  @override
  void initState() {
    super.initState();
    fetchBikeDetails();
  }

  Future<void> fetchBikeDetails() async {
    try {
      final url =
          'https://gvksth6m-3000.inc1.devtunnels.ms/api/booking/bike/${widget.cycleId}?destinationHubId=${widget.destinationHubId}';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        setState(() {
          bikeData = decoded;
          isLoading = false;
        });
      } else {
        setState(() {
          error = json.decode(response.body)["message"] ?? "Failed to load";
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = 'Error: $e';
        isLoading = false;
      });
    }
  }

  Widget infoRow(String title, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (icon != null) Icon(icon, size: 20),
          if (icon != null) const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
          Text(value, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Bike Booking")),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : error.isNotEmpty
              ? Center(child: Text(error))
              : bikeData == null
                  ? const Center(child: Text("No Data"))
                  : Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Image.network(
                                    bikeData!['bikeImage'],
                                    height: 180,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.pedal_bike, size: 100),
                                  ),
                                ),
                                const SizedBox(height: 20),

                                Center(
                                  child: Text(
                                    "Cycle #${bikeData!['cycleNumber']}",
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Divider(),

                                infoRow(
                                  "Battery Level",
                                  "${bikeData!['battery']['percentage']}%",
                                  icon: Icons.battery_full,
                                ),
                                infoRow(
                                  "Estimated Range",
                                  "${bikeData!['battery']['estimatedRangeKm']} km",
                                  icon: Icons.bolt,
                                ),
                                infoRow(
                                  "Distance",
                                  "${bikeData!['trip']['distanceKm']} km",
                                  icon: Icons.route,
                                ),
                                infoRow(
                                  "Ride Time",
                                  "${bikeData!['trip']['estimatedTimeMinutes']} min",
                                  icon: Icons.timer,
                                ),
                                infoRow(
                                  "Estimated Price",
                                  "₹${bikeData!['trip']['estimatedPrice']}",
                                  icon: Icons.currency_rupee,
                                ),
                                const Divider(),
                                infoRow(
                                  "Status",
                                  bikeData!['status'],
                                  icon: Icons.info_outline,
                                ),
                                infoRow(
                                  "Lock",
                                  bikeData!['isLocked'] ? "Locked" : "Unlocked",
                                  icon: Icons.lock,
                                ),
                              ],
                            ),
                          ),
                        ),

                        /// ✅ PASS cycleId + cycleNumber PROPERLY
                        Container(
                          padding: const EdgeInsets.all(16),
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PaymentScreen(
                                    amount: double.parse(
                                      bikeData!['trip']['estimatedPrice']
                                          .toString(),
                                    ),
                                    cycleId: widget.cycleId,
                                    cycleNumber:
                                        bikeData!['cycleNumber'].toString(),
                                  ),
                                ),
                              );
                            },
                            child: const Text("Continue with Payment"),
                          ),
                        ),
                      ],
                    ),
    );
  }
}
