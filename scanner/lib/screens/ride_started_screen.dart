import 'package:flutter/material.dart';

class RideStartedScreen extends StatelessWidget {
  final String cycleNumber;

  const RideStartedScreen({
    super.key,
    required this.cycleNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Ride Started"),
        backgroundColor: Colors.green,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.pedal_bike, size: 80, color: Colors.green),
              const SizedBox(height: 20),
              Text(
                "Cycle $cycleNumber allocated to you",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "Your ride has started 🚴‍♂️",
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
