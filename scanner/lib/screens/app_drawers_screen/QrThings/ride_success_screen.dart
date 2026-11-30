import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class RideSuccessScreen extends StatefulWidget {
  const RideSuccessScreen({super.key});

  @override
  State<RideSuccessScreen> createState() => _RideSuccessScreenState();
}

class _RideSuccessScreenState extends State<RideSuccessScreen> {
  final FlutterTts flutterTts = FlutterTts();

  final String message =
      "Congratulations! You have been allotted the bicycle. Enjoy your ride.";

  @override
  void initState() {
    super.initState();
    _speakMessage();
  }

  Future<void> _speakMessage() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setVolume(1.0);
    await flutterTts.setPitch(1.0);

    await flutterTts.speak(message);
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green.shade50,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 100,
              ),
              SizedBox(height: 30),
              Text(
                "Bicycle Allotted 🎉",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 20),
              Text(
                "Congratulations!\nYou have been allotted the bicycle.\nEnjoy your ride 🚴‍♂️",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}