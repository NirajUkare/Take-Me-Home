import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:manymore/screens/app_drawers_screen/QrThings/ride_success_screen.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:firebase_database/firebase_database.dart';

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  String scannedData = "";
  bool isProcessing = false;

  late MobileScannerController controller;

  final DatabaseReference rootRef =
      FirebaseDatabase.instance.ref().child("bookings");

  @override
  void initState() {
    super.initState();
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  Future<void> verifyBooking(String data) async {
    try {
      if (data.trim() == "offline") {
        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const RideSuccessScreen(),
          ),
        );
        return;
      }

      final decoded = jsonDecode(data);

      final bookingId = decoded["bookingId"];
      final sourceHubQR = decoded["sourceHub"];
      final destHubQR = decoded["destinationHub"];
      final bicycleIdQR = decoded["bicycleId"];

      DatabaseReference hubToHubRef =
          rootRef.child("hub_to_hub").child(bookingId);

      DatabaseReference rentalRef =
          rootRef.child("rental").child(bookingId);

      DataSnapshot snapshot = await hubToHubRef.get();

      bool isHubToHub = true;

      if (!snapshot.exists) {
        snapshot = await rentalRef.get();
        isHubToHub = false;

        if (!snapshot.exists) {
          showWrongCode();
          return;
        }
      }

      final bookingData =
          Map<String, dynamic>.from(snapshot.value as Map);

      if (bookingData["bookingStatus"] != "booked" ||
          bookingData["sourceHub"] != sourceHubQR ||
          bookingData["destinationHub"] != destHubQR ||
          bookingData["bicycleId"] != bicycleIdQR) {
        showWrongCode();
        return;
      }

      if (isHubToHub) {
        await hubToHubRef.update({"bookingStatus": "alloted"});
      } else {
        await rentalRef.update({"bookingStatus": "alloted"});
      }

 await FirebaseDatabase.instance
    .ref()
    .child("QRcode")
    .child(bookingId.toString())
    .set({
  "verified": true,
});

Future.delayed(const Duration(seconds: 10), () async {
  await FirebaseDatabase.instance
      .ref()
      .child("QRcode")
      .child(bookingId.toString())
      .update({
    "verified": false,
  });
});

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const RideSuccessScreen(),
        ),
      );
    } catch (e) {
      showWrongCode();
    }
  }

  void showWrongCode() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Wrong QR Code")),
    );
    Navigator.pop(context);
  }

  void stopScanning(String data) async {
    if (isProcessing) return;

    isProcessing = true;

    setState(() {
      scannedData = data;
    });

    controller.stop();

    await verifyBooking(data);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("QR Scanner"),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (barcodeCapture) {
              final barcode = barcodeCapture.barcodes.first;
              final String? code = barcode.rawValue;

              if (code != null) {
                stopScanning(code);
              }
            },
          ),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.green,
                  width: 4,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}