import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

class SeedBicyclesScreen extends StatefulWidget {
  const SeedBicyclesScreen({super.key});

  @override
  State<SeedBicyclesScreen> createState() => _SeedBicyclesScreenState();
}

class _SeedBicyclesScreenState extends State<SeedBicyclesScreen> {
  bool isLoading = false;

  static const int bikesPerHub = 20;
  static const String bikeIdPrefix = 'A_';
  static const int bikeIdStart = 1001;

  /// hubDocumentId (from the EV-Hubs seed) -> locality
  /// Must match the document ids and localities in SeedEVHubsScreen.
  static const Map<String, String> hubLocalities = {
    'swargate_msrtc': 'Swargate',
    'swargate_pmpml': 'Swargate',
    'wakdewadi': 'Shivajinagar',
    'pune_station': 'Pune Station',
    'manapa': 'Shivajinagar',
    'katraj': 'Katraj',
    'hadapsar': 'Hadapsar',
    'kothrud': 'Kothrud',
    'market_yard': 'Market Yard',
    'pulgate': 'Pulgate',
    'shivajinagar_depot': 'Shivajinagar',
    'deccan_gymkhana': 'Deccan Gymkhana',
    'pune_university': 'Ganeshkhind',
    'aundh_gaon': 'Aundh',
    'balewadi_depot': 'Balewadi',
    'hinjawadi_jakat_naka': 'Hinjawadi',
    'hinjawadi_msrtc': 'Hinjawadi',
    'maan_depot': 'Hinjawadi Phase 3',
    'chandani_chowk': 'Bavdhan',
    'bhekrainagar_depot': 'Fursungi',
    'kondhwa': 'Kondhwa',
    'yerwada': 'Yerwada',
    'kesnand_phata': 'Wagholi',
    'vallabhnagar_pcmc': 'Pimpri',
    'bhosari_terminal': 'Bhosari',
    'nigdi_bhakti_shakti': 'Nigdi',
    'chaphekar_chowk': 'Chinchwad',
    'alandi_stand': 'Alandi',
  };

  /// Builds flat update paths so existing data outside this list is kept:
  /// "bicycles/Swargate/swargate_msrtc/A_1001": {"availability": false}
  ///
  /// A single counter runs across all hubs, so every bike ID is unique.
  Map<String, dynamic> buildBicycleUpdates() {
    final updates = <String, dynamic>{};
    var counter = bikeIdStart;

    hubLocalities.forEach((hubId, locality) {
      for (var i = 0; i < bikesPerHub; i++) {
        final bikeId = '$bikeIdPrefix$counter';
        updates['bicycles/$locality/$hubId/$bikeId'] = {
          'availability': true,
        };
        counter++;
      }
    });

    return updates;
  }

  Future<void> insertBicycles() async {
    setState(() => isLoading = true);

    try {
      final updates = buildBicycleUpdates();

      await FirebaseDatabase.instance.ref().update(updates);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${updates.length} bicycles inserted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error inserting bicycles: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalHubs = hubLocalities.length;
    final totalBikes = totalHubs * bikesPerHub;
    final lastId = bikeIdStart + totalBikes - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seed Bicycles'),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$totalHubs hubs × $bikesPerHub bikes = $totalBikes bicycles'),
            Text('IDs: $bikeIdPrefix$bikeIdStart to $bikeIdPrefix$lastId'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: isLoading ? null : insertBicycles,
              icon: isLoading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.pedal_bike),
              label: Text(isLoading ? 'Inserting...' : 'Insert Bicycles'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}