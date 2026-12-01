
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SeedEVHubsScreen extends StatefulWidget {
  const SeedEVHubsScreen({super.key});

  @override
  State<SeedEVHubsScreen> createState() =>
      _SeedEVHubsScreenState();
}

class _SeedEVHubsScreenState extends State<SeedEVHubsScreen> {
  bool isLoading = false;

 final Map<String, Map<String, dynamic>> evHubs = {
  // --- Existing Locations ---
  "swargate_msrtc": {
    "name": "Swargate MSRTC Bus Stand",
    "locality": "Swargate",
    "lat": 18.4999546,
    "long": 73.8590071,
    "type": "bus_terminal",
    "operator": "MSRTC",
    "status": "proposed"
  },
  "swargate_pmpml": {
    "name": "Swargate PMPML Bus Stand",
    "locality": "Swargate",
    "lat": 18.4991536,
    "long": 73.8578988,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "wakdewadi": {
    "name": "New Wakdewadi MSRTC Bus Stand",
    "locality": "Shivajinagar",
    "lat": 18.5434148,
    "long": 73.8523989,
    "type": "bus_terminal",
    "operator": "MSRTC",
    "status": "proposed"
  },
  "pune_station": {
    "name": "Pune Station Bus Terminus",
    "locality": "Pune Station",
    "lat": 18.5278721,
    "long": 73.8722550,
    "type": "bus_terminal",
    "operator": "MSRTC",
    "status": "proposed"
  },
  "manapa": {
    "name": "Manapa Bhavan Bus Station",
    "locality": "Shivajinagar",
    "lat": 18.5230248,
    "long": 73.8536962,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "katraj": {
    "name": "Katraj PMPML Bus Stand",
    "locality": "Katraj",
    "lat": 18.4476014,
    "long": 73.8584807,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "hadapsar": {
    "name": "Hadapsar Gadital Bus Stand",
    "locality": "Hadapsar",
    "lat": 18.5002932,
    "long": 73.9392000,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "kothrud": {
    "name": "Kothrud Bus Depot",
    "locality": "Kothrud",
    "lat": 18.5065196,
    "long": 73.7952473,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "market_yard": {
    "name": "Market Yard Bus Depot",
    "locality": "Market Yard",
    "lat": 18.4836088,
    "long": 73.8708281,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "pulgate": {
    "name": "Pulgate Bus Stand",
    "locality": "Pulgate",
    "lat": 18.5060637,
    "long": 73.8820992,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },

  // --- Central & Inner Suburbs ---
  "shivajinagar_depot": {
    "name": "Shivajinagar PMPML Bus Depot",
    "locality": "Shivajinagar",
    "lat": 18.5341600,
    "long": 73.8482600,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "deccan_gymkhana": {
    "name": "Deccan Gymkhana Bus Stand",
    "locality": "Deccan Gymkhana",
    "lat": 18.5163600,
    "long": 73.8431100,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },
  "pune_university": {
    "name": "Savitribai Phule Pune University Bus Stop",
    "locality": "Ganeshkhind",
    "lat": 18.5436100,
    "long": 73.8270800,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },

  // --- West Pune & IT Corridor ---
  "aundh_gaon": {
    "name": "Aundh Gaon PMPML Bus Parking",
    "locality": "Aundh",
    "lat": 18.5668500,
    "long": 73.8123500,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "balewadi_depot": {
    "name": "Balewadi Bus Depot",
    "locality": "Balewadi",
    "lat": 18.5732200,
    "long": 73.7650700,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "hinjawadi_jakat_naka": {
    "name": "Hinjawadi Phase 1 Jakat Naka Bus Stand",
    "locality": "Hinjawadi",
    "lat": 18.5909800,
    "long": 73.7469400,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },
  "hinjawadi_msrtc": {
    "name": "Hinjawadi MSRTC Bus Stand",
    "locality": "Hinjawadi",
    "lat": 18.5913900,
    "long": 73.7569400,
    "type": "bus_stand",
    "operator": "MSRTC",
    "status": "proposed"
  },
  "maan_depot": {
    "name": "Maan Bus Depot",
    "locality": "Hinjawadi Phase 3",
    "lat": 18.5881000,
    "long": 73.7029000,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "chandani_chowk": {
    "name": "Chandani Chowk MSRTC Bus Stop",
    "locality": "Bavdhan",
    "lat": 18.5078300,
    "long": 73.7822400,
    "type": "bus_stand",
    "operator": "MSRTC",
    "status": "proposed"
  },

  // --- East & South-East Pune ---
  "bhekrainagar_depot": {
    "name": "Bhekrainagar PMPML Bus Depot",
    "locality": "Fursungi",
    "lat": 18.4844200,
    "long": 73.9529700,
    "type": "bus_depot",
    "operator": "PMPML",
    "status": "proposed"
  },
  "kondhwa": {
    "name": "Kondhwa Bus Station",
    "locality": "Kondhwa",
    "lat": 18.4730700,
    "long": 73.8890500,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },
  "yerwada": {
    "name": "Yerwada Transit Hub",
    "locality": "Yerwada",
    "lat": 18.5453000,
    "long": 73.8866200,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },
  "kesnand_phata": {
    "name": "Wagholi Kesnand Phata PMPML Bus Stand",
    "locality": "Wagholi",
    "lat": 18.5807000,
    "long": 73.9877100,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },

  // --- North Pune & PCMC ---
  "vallabhnagar_pcmc": {
    "name": "Pimpri-Chinchwad MSRTC Bus Stand (Vallabhnagar)",
    "locality": "Pimpri",
    "lat": 18.6150900,
    "long": 73.8159300,
    "type": "bus_terminal",
    "operator": "MSRTC",
    "status": "proposed"
  },
  "bhosari_terminal": {
    "name": "Bhosari Bus Terminal",
    "locality": "Bhosari",
    "lat": 18.6244600,
    "long": 73.8514700,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "nigdi_bhakti_shakti": {
    "name": "Nigdi Bhakti Shakti Bus Terminus",
    "locality": "Nigdi",
    "lat": 18.6598422,
    "long": 73.7772680,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  },
  "chaphekar_chowk": {
    "name": "Chaphekar Chowk Bus Station",
    "locality": "Chinchwad",
    "lat": 18.6283000,
    "long": 73.7845000,
    "type": "bus_stand",
    "operator": "PMPML",
    "status": "proposed"
  },
  "alandi_stand": {
    "name": "Alandi PMPML Bus Stand",
    "locality": "Alandi",
    "lat": 18.6744300,
    "long": 73.8972700,
    "type": "bus_terminal",
    "operator": "PMPML",
    "status": "proposed"
  }
};

  Future<void> insertEVHubs() async {
    setState(() {
      isLoading = true;
    });

    try {
      final db = FirebaseFirestore.instance;

      final batch = db.batch();

      evHubs.forEach((id, data) {
        final docRef = db.collection("EV-Hubs").doc(id);

        batch.set(docRef, data);
      });

      await batch.commit();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("10 EV Hubs inserted successfully!"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error inserting EV Hubs: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Seed EV Hubs"),
      ),
      body: Center(
        child: ElevatedButton.icon(
          onPressed: isLoading ? null : insertEVHubs,
          icon: isLoading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.cloud_upload),
          label: Text(
            isLoading ? "Inserting..." : "Insert Pune EV Hubs",
          ),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),
          ),
        ),
      ),
    );
  }
}
