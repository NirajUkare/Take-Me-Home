import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(
    home: ConvoyMapSimulationScreen(), debugShowCheckedModeBanner: false));
// temp
// -----------------------------------------------------------------------------
// MODELS
// -----------------------------------------------------------------------------
class Commuter {
  final String name;
  final String timeString;
  final double individualCost;
  final String avatarUrl;
  final Alignment initialLocation;
  final bool isMatch;

  Commuter(this.name, this.timeString, this.individualCost, this.avatarUrl,
      this.initialLocation, this.isMatch);
}

// -----------------------------------------------------------------------------
// SCREEN 1: THE MAP RADAR SIMULATION
// -----------------------------------------------------------------------------
class ConvoyMapSimulationScreen extends StatefulWidget {
  const ConvoyMapSimulationScreen({super.key});

  @override
  State<ConvoyMapSimulationScreen> createState() =>
      _ConvoyMapSimulationScreenState();
}

class _ConvoyMapSimulationScreenState extends State<ConvoyMapSimulationScreen> {
  int daysAnalysed = 0;
  Timer? dayTimer;
  bool patternDetected = false;

  final List<Commuter> allCommuters = [
    Commuter("Rahul", "8:25 AM", 55, "https://i.pravatar.cc/150?u=rahul",
        const Alignment(-0.6, -0.4), true),
    Commuter("Priya", "8:30 AM", 60, "https://i.pravatar.cc/150?u=priya",
        const Alignment(-0.3, -0.7), true),
    Commuter("Amit", "8:25 AM", 58, "https://i.pravatar.cc/150?u=amit",
        const Alignment(-0.8, -0.2), true),
    Commuter("Sneha", "8:35 AM", 50, "https://i.pravatar.cc/150?u=sneha",
        const Alignment(-0.4, -0.1), true),
    Commuter("Vikram", "10:15 AM", 65, "https://i.pravatar.cc/150?u=vikram",
        const Alignment(-0.5, -0.5), false),
    Commuter("Neha", "10:30 AM", 60, "https://i.pravatar.cc/150?u=neha",
        const Alignment(-0.7, -0.3), false),
    Commuter("Rohan", "7:10 AM", 120, "https://i.pravatar.cc/150?u=rohan",
        const Alignment(0.6, 0.5), false),
    Commuter("Kavita", "9:45 AM", 45, "https://i.pravatar.cc/150?u=kavita",
        const Alignment(0.8, -0.6), false),
    Commuter("Arjun", "6:30 AM", 40, "https://i.pravatar.cc/150?u=arjun",
        const Alignment(0.7, -0.1), false),
    Commuter("Pooja", "8:15 AM", 90, "https://i.pravatar.cc/150?u=pooja",
        const Alignment(0.1, 0.8), false),
  ];

  @override
  void initState() {
    super.initState();
    dayTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      if (mounted) setState(() => daysAnalysed++);

      if (daysAnalysed == 14) {
        timer.cancel();
        if (mounted) setState(() => patternDetected = true);

        final matchedConvoy = allCommuters.where((c) => c.isMatch).toList();

        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => ConvoyAlertScreen(commuters: matchedConvoy),
              ),
            );
          }
        });
      }
    });
  }

  @override
  void dispose() {
    dayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Using Sky Blue theme color
    const Color themeSkyBlue = Color(0xFF00BFFF);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        title: const Text("Routine Discovery",
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.05,
              child: Image.network(
                "https://www.transparenttextures.com/patterns/carbon-fibre.png",
                repeat: ImageRepeat.repeat,
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: patternDetected ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 600),
            child: Align(
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        color: themeSkyBlue.withOpacity(0.15),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.location_on,
                        size: 45, color: themeSkyBlue),
                  ),
                  const SizedBox(height: 12),
                  const Text("Blue Ridge Gate 1",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black87)),
                ],
              ),
            ),
          ),
          ...allCommuters.map((user) {
            final targetAlignment = (patternDetected && user.isMatch)
                ? const Alignment(0, 0)
                : user.initialLocation;

            final targetOpacity =
                (patternDetected && !user.isMatch) ? 0.0 : 1.0;

            return AnimatedAlign(
              duration: const Duration(milliseconds: 1200),
              curve: Curves.elasticOut,
              alignment: targetAlignment,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 800),
                opacity: targetOpacity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: user.isMatch ? themeSkyBlue : Colors.grey,
                            width: 2.5),
                      ),
                      child: CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.white,
                          backgroundImage: NetworkImage(user.avatarUrl)),
                    ),
                    if (!patternDetected)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: const [
                              BoxShadow(color: Colors.black12, blurRadius: 2)
                            ]),
                        child: Text(user.timeString,
                            style: const TextStyle(
                                fontSize: 9, fontWeight: FontWeight.w900)),
                      )
                  ],
                ),
              ),
            );
          }).toList(),
          Positioned(
            bottom: 40,
            left: 25,
            right: 25,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: themeSkyBlue.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10))
                  ]),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      value: daysAnalysed / 14,
                      strokeWidth: 3,
                      color: themeSkyBlue,
                      backgroundColor: Colors.white10,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patternDetected
                              ? "CLUSTER FOUND"
                              : "ANALYZING PATTERNS",
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              letterSpacing: 1.2),
                        ),
                        Text("Day $daysAnalysed of 14 Historical Data",
                            style: TextStyle(
                                color: Colors.grey.shade500, fontSize: 13)),
                      ],
                    ),
                  ),
                  if (patternDetected)
                    const Icon(Icons.auto_awesome, color: themeSkyBlue)
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SCREEN 2: DYNAMIC ALERT SCREEN
// -----------------------------------------------------------------------------
class ConvoyAlertScreen extends StatelessWidget {
  final List<Commuter> commuters;
  const ConvoyAlertScreen({super.key, required this.commuters});

  @override
  Widget build(BuildContext context) {
    const Color themeSkyBlue = Color(0xFF00BFFF);
    int totalPeople = commuters.length;
    double sharedAutoCost = 80.0;
    double costPerPerson = sharedAutoCost / totalPeople;
    double mySavings = 60.0 - costPerPerson;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text("Convoy Identified",
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        leading: const Icon(Icons.arrow_back_ios, color: Colors.black),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [themeSkyBlue, Color(0xFF0096FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    const Text("ESTIMATED SAVINGS",
                        style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1)),
                    const SizedBox(height: 8),
                    Text("₹${mySavings.toStringAsFixed(0)} Saved",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12)),
                      child: const Text("8:30 AM • Blue Ridge Gate 1",
                          style: TextStyle(color: Colors.white, fontSize: 13)),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Text("The Convoy Crew",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              // Horizontal list of crew
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: commuters.length,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.only(right: 20),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundImage:
                                NetworkImage(commuters[index].avatarUrl),
                          ),
                          const SizedBox(height: 8),
                          Text(commuters[index].name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
              _priceRow("Individual Auto", "₹60", Colors.grey),
              const SizedBox(height: 12),
              _priceRow("Convoy Share", "₹${costPerPerson.toStringAsFixed(0)}",
                  themeSkyBlue,
                  isBold: true),
              const Divider(height: 40),
              Row(
                children: [
                  const Icon(Icons.eco, color: Colors.green),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                        "This trip reduces 1.2kg of CO2 emissions from Hinjewadi traffic.",
                        style: TextStyle(color: Colors.green, fontSize: 13)),
                  )
                ],
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: () {
                    Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ConvoyJoinSuccess()));
                  },
                  child: const Text("Confirm & Match",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _priceRow(String label, String price, Color color,
      {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: Colors.black87,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(price,
            style: TextStyle(
                color: color,
                fontSize: isBold ? 20 : 16,
                fontWeight: isBold ? FontWeight.w900 : FontWeight.bold)),
      ],
    );
  }
}

class ConvoyJoinSuccess extends StatelessWidget {
  const ConvoyJoinSuccess({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF00BFFF), size: 100),
            const SizedBox(height: 24),
            const Text("Convoy Confirmed!",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text("Meet your crew at 8:25 AM tomorrow.",
                style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 40),
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("Dismiss",
                    style: TextStyle(color: Colors.black)))
          ],
        ),
      ),
    );
  }
}