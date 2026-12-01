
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
          MaterialPageRoute(builder: (_) => const RideSuccessScreen()),
        );
        return;
      }

      final decoded = jsonDecode(data);
      if (decoded is! Map) {
        showWrongCode();
        return;
      }

      final bookingId = decoded["bookingId"]?.toString();
      final bookingType = decoded["bookingType"]?.toString();

      if (bookingId == null ||
          bookingId.isEmpty ||
          (bookingType != "hub_to_hub" && bookingType != "rental")) {
        showWrongCode();
        return;
      }

      // The main app stores each type in its own folder
      final DatabaseReference bookingRef =
          FirebaseDatabase.instance.ref("bookings/$bookingType/$bookingId");

      final DataSnapshot snapshot = await bookingRef.get();

      if (!snapshot.exists || snapshot.value is! Map) {
        showWrongCode();
        return;
      }

      final bookingData = Map<dynamic, dynamic>.from(snapshot.value as Map);

      // Compare only fields that don't change after the QR is made.
      // createdAt is left out because the QR doesn't contain it.
      final bool sameTrip = bookingType == "rental"
          ? decoded["submissionHub"] == bookingData["submissionHub"]
          : decoded["destinationHub"] == bookingData["destinationHub"];

      final bool isValid =
          decoded["bookingId"] == bookingData["bookingId"] &&
          decoded["sourceHub"] == bookingData["sourceHub"] &&
          decoded["sourceLocality"] == bookingData["sourceLocality"] &&
          decoded["bicycleId"] == bookingData["bicycleId"] &&
          decoded["userPhone"] == bookingData["userPhone"] &&
          (decoded["price"] as num?) == (bookingData["price"] as num?) &&
          sameTrip;

      if (!isValid || bookingData["bookingStatus"] != "booked") {
        showWrongCode();
        return;
      }

      // Main app listens for this and starts the ride
      await bookingRef.update({"bookingStatus": "alloted"});

      await FirebaseDatabase.instance
          .ref("QRcode/$bookingId")
          .set({"verified": true});

      Future.delayed(const Duration(seconds: 10), () async {
        await FirebaseDatabase.instance
            .ref("QRcode/$bookingId")
            .update({"verified": false});
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RideSuccessScreen()),
      );
    } catch (e) {
      debugPrint("QR Verification Error: $e");
      showWrongCode();
    }
  }

  void showWrongCode() {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Wrong QR Code"),
      ),
    );

    Navigator.pop(context);
  }

  void stopScanning(String data) async {
    if (isProcessing) return;

    isProcessing = true;

    setState(() {
      scannedData = data;
    });

    await controller.stop();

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
