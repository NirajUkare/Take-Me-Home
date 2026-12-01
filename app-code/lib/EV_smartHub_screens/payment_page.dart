import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import './qr_code_screen.dart';

class PaymentPage extends StatefulWidget {
  final Map<String, dynamic>? bookingData;

  const PaymentPage({super.key, this.bookingData});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  bool isProcessing = false;
  String? selectedMethod;

  final DatabaseReference bicyclesRef =
      FirebaseDatabase.instance.ref("bicycles");

  // Hub-to-hub and rental bookings stored in separate sub-paths
  final DatabaseReference hubToHubRef =
      FirebaseDatabase.instance.ref("bookings/hub_to_hub");

  final DatabaseReference rentalRef =
      FirebaseDatabase.instance.ref("bookings/rental");

  final List<Map<String, dynamic>> paymentMethods = [
    {"title": "Google Pay", "icon": Icons.account_balance_wallet},
    {"title": "PhonePe", "icon": Icons.phone_android},
    {"title": "Paytm", "icon": Icons.payment},
    {"title": "Credit / Debit Card", "icon": Icons.credit_card},
    {"title": "UPI ID", "icon": Icons.qr_code},
  ];

  /// Returns the signed-in user's phone number from Firebase Auth.
  /// Falls back to the UID when no phone number is available
  /// (for example, if the user signed in with Google or email).
  /// Returns null if nobody is signed in.
  String? _currentUserId() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final phone = user.phoneNumber;
    if (phone != null && phone.isNotEmpty) return phone;

    for (final info in user.providerData) {
      final providerPhone = info.phoneNumber;
      if (providerPhone != null && providerPhone.isNotEmpty) {
        return providerPhone;
      }
    }

    return user.uid;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bookingData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment')),
        body: const Center(child: Text('No booking data available')),
      );
    }

    final data = widget.bookingData!;
    final bool isRental = data['bookingType'] == 'rental';

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(isRental ? "Rental Payment" : "Payment"),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ─── Order Summary ─────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isRental ? Icons.pedal_bike : Icons.route,
                        color: const Color(0xFF2563EB),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isRental ? "Rental Booking" : "Hub-to-Hub Booking",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  const Text(
                    "Total Amount",
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "₹ ${(data['price'] as num).toStringAsFixed(2)}",
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isRental) ...[
                    _summaryRow(
                      Icons.location_on,
                      "Pickup Hub",
                      "${data['sourceHub']}",
                    ),
                    _summaryRow(
                      Icons.flag,
                      "Submission Hub",
                      data['sameHub'] == true
                          ? "${data['submissionHub']} (same)"
                          : "${data['submissionHub']}",
                    ),
                    _summaryRow(
                      Icons.calendar_today,
                      "Date",
                      "${data['scheduledDate']}",
                    ),
                    _summaryRow(
                      Icons.access_time,
                      "Time",
                      "${data['startTime']} → ${data['endTime']}",
                    ),
                    _summaryRow(
                      Icons.timer,
                      "Duration",
                      "${(data['durationMinutes'] as num) ~/ 60}h ${(data['durationMinutes'] as num) % 60}m",
                    ),
                    if ((data['distanceKm'] as num) > 0)
                      _summaryRow(
                        Icons.straighten,
                        "Drop-off distance",
                        "${(data['distanceKm'] as num).toStringAsFixed(2)} km",
                      ),
                  ] else ...[
                    _summaryRow(
                      Icons.location_on,
                      "From",
                      "${data['sourceHub']}",
                    ),
                    _summaryRow(Icons.flag, "To", "${data['destHub']}"),
                    _summaryRow(
                      Icons.straighten,
                      "Distance",
                      "${(data['distanceKm'] as num).toStringAsFixed(2)} km",
                    ),
                    _summaryRow(
                      Icons.timer,
                      "Estimated Time",
                      "${data['estimatedMinutes']} min",
                    ),
                  ],
                ],
              ),
            ),

            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Choose Payment Method",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: ListView(
                children: paymentMethods
                    .map((m) => _paymentTile(
                          m["title"] as String,
                          m["icon"] as IconData,
                        ))
                    .toList(),
              ),
            ),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (selectedMethod == null || isProcessing)
                    ? null
                    : _processPayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: isProcessing
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        selectedMethod == null
                            ? "Select a Method"
                            : "Pay ₹${(data['price'] as num).toStringAsFixed(2)}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
            TextButton(
              onPressed: isProcessing ? null : () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Colors.grey),
            const SizedBox(width: 8),
            Text(
              "$label: ",
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _paymentTile(String title, IconData icon) => Card(
        child: RadioListTile<String>(
          value: title,
          groupValue: selectedMethod,
          onChanged: (v) => setState(() => selectedMethod = v),
          title: Text(title),
          secondary: Icon(icon, color: const Color(0xFF2563EB)),
        ),
      );

  // =====================================================
  // MAIN BOOKING LOGIC
  // =====================================================
  Future<void> _processPayment() async {
    setState(() => isProcessing = true);

    // Simulated payment processing delay
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    final data = widget.bookingData!;
    final bool isRental = data['bookingType'] == 'rental';

    // Tracks a bike we locked, so we can release it if booking fails
    String? lockedBikeId;
    String? lockedHubPath;

    try {
      // ─── Identify the user from Firebase Auth ───────────
      final userPhone = _currentUserId();
      if (userPhone == null) {
        throw Exception("Please log in before booking");
      }

      final sourceLocality = data['sourceLocality'] as String;
      final sourceHub = data['sourceHub'] as String;

      // ─── Find & atomically claim an available bicycle ───
      final hubRef = bicyclesRef.child(sourceLocality).child(sourceHub);
      final hubSnap = await hubRef.get();

      if (!hubSnap.exists || hubSnap.value is! Map) {
        throw Exception("No bicycles at hub");
      }

      final bikesMap = Map<dynamic, dynamic>.from(hubSnap.value as Map);

      String? allocatedBikeId;
      for (final entry in bikesMap.entries) {
        final bike = entry.value;
        if (bike is! Map || bike['availability'] != true) continue;

        final bikeId = entry.key.toString();
        final bikeFromServer = Map<dynamic, dynamic>.from(bike);

        // The transaction re-checks the bike on the server before writing,
        // so two users cannot claim the same bike.
        final result = await hubRef.child(bikeId).runTransaction((current) {
          // Local cache may be empty on the first call (current == null).
          // Returning a value anyway lets Firebase verify it against the
          // server, which then calls this handler again with the real data.
          if (current == null) {
            final updated = Map<dynamic, dynamic>.from(bikeFromServer);
            updated['availability'] = false;
            updated['allocated_to'] = userPhone;
            return Transaction.success(updated);
          }

          // Real data from the server: only claim if still available
          if (current is! Map || current['availability'] != true) {
            return Transaction.abort();
          }

          final updated = Map<dynamic, dynamic>.from(current);
          updated['availability'] = false;
          updated['allocated_to'] = userPhone;
          return Transaction.success(updated);
        });

        if (result.committed) {
          allocatedBikeId = bikeId;
          lockedBikeId = bikeId;
          lockedHubPath = 'bicycles/$sourceLocality/$sourceHub';
          break;
        }
      }

      if (allocatedBikeId == null) {
        throw Exception("No available bicycle at this hub");
      }

      // ─── Create the booking ─────────────────────────────
      Map<String, dynamic> bookingPayload;

      if (isRental) {
        final bookingRef = rentalRef.push();

        bookingPayload = {
          "bookingId": bookingRef.key,
          "bookingType": "rental",
          "userPhone": userPhone,
          "sourceLocality": sourceLocality,
          "sourceHub": sourceHub,
          "submissionLocality": data['submissionLocality'],
          "submissionHub": data['submissionHub'],
          "sameHub": data['sameHub'] ?? true,
          "bicycleId": allocatedBikeId,
          "scheduledDate": data['scheduledDate'],
          "startTime": data['startTime'],
          "endTime": data['endTime'],
          "durationMinutes": data['durationMinutes'],
          "distanceKm": data['distanceKm'],
          "price": data['price'],
          "bookingStatus": "booked",
          "penaltyCharge": 0,
          "createdAt": ServerValue.timestamp,
        };

        await bookingRef.set(bookingPayload);
      } else {
        final bookingRef = hubToHubRef.push();

        final int allocatedMinutes =
            (data['estimatedMinutes'] as num).toInt() +
                (data['extraMinutes'] as num? ?? 0).toInt();

        bookingPayload = {
          "bookingId": bookingRef.key,
          "bookingType": "hub_to_hub",
          "userPhone": userPhone,
          "sourceLocality": sourceLocality,
          "sourceHub": sourceHub,
          "destLocality": data['destLocality'],
          "destinationHub": data['destHub'],
          "bicycleId": allocatedBikeId,
          "distanceKm": data['distanceKm'],
          "allocatedMinutes": allocatedMinutes,
          "price": data['price'],
          "bookingStatus": "booked",
          "createdAt": ServerValue.timestamp,
        };

        await bookingRef.set(bookingPayload);
      }

      // Booking saved, so the bike stays locked for this user
      lockedBikeId = null;

      if (!mounted) return;
      setState(() => isProcessing = false);

      // Navigate to QR screen, remove intermediate routes from stack
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => QRCodeScreen(qrData: bookingPayload),
        ),
        (route) => route.isFirst,
      );
    } catch (e) {
      // If the bike was locked but the booking failed, release it
      if (lockedBikeId != null && lockedHubPath != null) {
        try {
          await FirebaseDatabase.instance
              .ref('$lockedHubPath/$lockedBikeId')
              .update({
            'availability': true,
            'allocated_to': null,
          });
        } catch (_) {
          // Release failed; the bike may need a manual reset in the console
        }
      }

      if (!mounted) return;
      setState(() => isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Booking failed: $e")),
      );
    }
  }
}