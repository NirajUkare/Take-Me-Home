import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'ride_started_screen.dart';

class QRCodeScreen extends StatefulWidget {
  final String cycleId;
  final String cycleNumber;

  const QRCodeScreen({
    super.key,
    required this.cycleId,
    required this.cycleNumber,
  });

  @override
  State<QRCodeScreen> createState() => _QRCodeScreenState();
}

class _QRCodeScreenState extends State<QRCodeScreen> {
  Timer? _timer;
  bool isVerified = false;

  /// 🔐 Dummy hash generator
  String generateHash() {
    return "LOCK_${widget.cycleId}";
  }

  @override
  void initState() {
    super.initState();
    startVerificationPolling();
  }

  /// 🔄 Call backend every 1 second
  void startVerificationPolling() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      verifyCycle();
    });
  }

  /// 🌐 Verify Cycle API
  Future<void> verifyCycle() async {
    if (isVerified) return;

    try {
      final response = await http.post(
        Uri.parse(
            "https://lsnvnm8c-3000.inc1.devtunnels.ms/api/verify/verify-cycle"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"cycleId": widget.cycleId}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data["exists"] == true) {
        isVerified = true;
        _timer?.cancel();

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RideStartedScreen(cycleNumber: widget.cycleNumber),
          ),
        );
      }
    } catch (e) {
      debugPrint("Verify error: $e");
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qrData = generateHash();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Unlock Cycle"),
        backgroundColor: Colors.blue,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              /// Instruction
              Text(
                "Please scan this QR to unlock Cycle ${widget.cycleNumber}",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 30),

              /// QR Code
              QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 220,
              ),

              const SizedBox(height: 20),

              /// Loading text
              const Text(
                "Waiting for verification...",
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
