import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:lastmile_transport/home.dart'; // EVMapScreen
import 'payment_page.dart';

const String kOrsApiKey = 'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6IjllZGNhM2Q4NGRiZjQzYmU4ZGFmNmY3NzE5NmNhOWNkIiwiaCI6Im11cm11cjY0In0=';

/// Firestore format:
/// EV-Hubs/{hubDocumentId}
/// {
///   "name": "Swargate MSRTC Bus Stand",
///   "locality": "Swargate",
///   "lat": 18.4999546,
///   "long": 73.8590071,
///   "type": "bus_terminal",
///   "operator": "MSRTC",
///   "status": "proposed"
/// }

class EVHub {
  final String id;
  final String name;
  final String locality;
  final double latitude;
  final double longitude;
  final String type;
  final String operator;
  final String status;

  const EVHub({
    required this.id,
    required this.name,
    required this.locality,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.operator,
    required this.status,
  });

  factory EVHub.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    double readCoordinate(dynamic value, String fieldName) {
      if (value is num) return value.toDouble();
      final parsed = double.tryParse(value?.toString() ?? '');
      if (parsed == null) {
        throw FormatException(
          'Invalid or missing $fieldName in EV-Hubs/${document.id}',
        );
      }
      return parsed;
    }

    return EVHub(
      id: document.id,
      name: (data['name'] ?? document.id).toString(),
      locality: (data['locality'] ?? '').toString(),
      latitude: readCoordinate(data['lat'], 'lat'),
      longitude: readCoordinate(data['long'], 'long'),
      type: (data['type'] ?? '').toString(),
      operator: (data['operator'] ?? '').toString(),
      status: (data['status'] ?? '').toString(),
    );
  }
}

/// Loads every hub directly from the flat EV-Hubs collection.
class EVHubRepository {
  static Future<List<EVHub>> fetchHubs() async {
    final snapshot =
        await FirebaseFirestore.instance.collection('EV-Hubs').get();

    final hubs = <EVHub>[];

    for (final document in snapshot.docs) {
      try {
        hubs.add(EVHub.fromDocument(document));
      } catch (e) {
        debugPrint('Skipping invalid hub ${document.id}: $e');
      }
    }

    hubs.sort((a, b) => a.name.compareTo(b.name));
    return hubs;
  }
}

/// Result of an ORS route calculation.
class RouteResult {
  final double distanceKm;
  final int durationMinutes;

  const RouteResult({
    required this.distanceKm,
    required this.durationMinutes,
  });
}

/// ORS directions helper used by both tabs.
class OrsRouteService {
  static const String _baseUrl =
      'https://api.heigit.org/openrouteservice/v2/directions/driving-car';

  static Future<RouteResult> calculateRoute({
    required double fromLat,
    required double fromLon,
    required double toLat,
    required double toLon,
  }) async {
    if (kOrsApiKey.isEmpty ) {
      throw Exception('ORS API key is not set.');
    }

    // ORS expects coordinates as "longitude,latitude".
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'api_key': kOrsApiKey,
        'start': '$fromLon,$fromLat',
        'end': '$toLon,$toLat',
      },
    );

    final response = await http.get(
      uri,
      headers: {'Accept': 'application/json, application/geo+json'},
    );

    if (response.statusCode != 200) {
      debugPrint('ORS status: ${response.statusCode}');
      debugPrint('ORS body: ${response.body}');
      throw Exception('ORS API error: ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final features = data['features'] as List<dynamic>?;

    if (features == null || features.isEmpty) {
      throw Exception('No route found between these hubs.');
    }

    final feature = features.first as Map<String, dynamic>;
    final summary = (feature['properties'] as Map<String, dynamic>)['summary']
        as Map<String, dynamic>;

    final distanceMeters = (summary['distance'] as num).toDouble();
    final durationSeconds = (summary['duration'] as num).toDouble();

    if (distanceMeters <= 0) {
      throw Exception('Could not calculate route distance.');
    }

    return RouteResult(
      distanceKm: distanceMeters / 1000,
      durationMinutes: (durationSeconds / 60).ceil(),
    );
  }
}

class EVSmartHubSearchPage extends StatefulWidget {
  const EVSmartHubSearchPage({super.key});

  @override
  State<EVSmartHubSearchPage> createState() => _EVSmartHubSearchPageState();
}

class _EVSmartHubSearchPageState extends State<EVSmartHubSearchPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('EV Hub Booking'),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.route), text: 'Hub to Hub'),
            Tab(icon: Icon(Icons.pedal_bike), text: 'Rental'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _HubToHubTab(),
          _RentalTab(),
        ],
      ),
    );
  }
}

// ============================================================
// TAB 1: HUB TO HUB
// ============================================================

class _HubToHubTab extends StatefulWidget {
  const _HubToHubTab();

  @override
  State<_HubToHubTab> createState() => _HubToHubTabState();
}

class _HubToHubTabState extends State<_HubToHubTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final DatabaseReference bicyclesRef =
      FirebaseDatabase.instance.ref('bicycles');

  List<EVHub> allHubs = [];

  EVHub? sourceHub;
  EVHub? destinationHub;

  double distanceKm = 0;
  int estimatedMinutes = 0;
  bool isLoadingHubs = true;
  bool isCalculatingDistance = false;

  @override
  void initState() {
    super.initState();
    _loadHubs();
  }

  Future<void> _loadHubs() async {
    try {
      final hubs = await EVHubRepository.fetchHubs();
      if (!mounted) return;

      setState(() {
        allHubs = hubs;
        isLoadingHubs = false;
      });

      if (hubs.isEmpty) {
        _showSnack('No valid EV hubs found in Firestore.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoadingHubs = false);
      _showSnack('Unable to load EV hubs: $e');
    }
  }

  Future<void> _calculateDistanceAndPrice() async {
    final source = sourceHub;
    final destination = destinationHub;

    if (source == null || destination == null) return;

    if (source.id == destination.id) {
      setState(() {
        distanceKm = 0;
        estimatedMinutes = 0;
        isCalculatingDistance = false;
      });
      _showSnack('Please select two different hubs.');
      return;
    }

    setState(() {
      isCalculatingDistance = true;
      distanceKm = 0;
      estimatedMinutes = 0;
    });

    try {
      final route = await OrsRouteService.calculateRoute(
        fromLat: source.latitude,
        fromLon: source.longitude,
        toLat: destination.latitude,
        toLon: destination.longitude,
      );

      if (!mounted) return;

      setState(() {
        distanceKm = route.distanceKm;
        estimatedMinutes = route.durationMinutes;
        isCalculatingDistance = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isCalculatingDistance = false);
      _showSnack('Distance calculation failed: $e');
    }
  }

  double get price => distanceKm * 5;

/// Returns true if at least one bike under bicycles/{locality}/{hubId}
/// has availability set to true (or the legacy string "yes").
Future<bool> hasAvailableBike(String locality, String hubId) async {
  final snapshot =
      await FirebaseDatabase.instance.ref('bicycles/$locality/$hubId').get();

  if (!snapshot.exists || snapshot.value is! Map) return false;

  final bikes = snapshot.value as Map;
  return bikes.values.any((bike) {
    if (bike is! Map) return false;
    final availability = bike['availability'];
    return availability == true || availability == 'yes';
  });
}
Future<bool> _checkBicycleAvailability() async {
  final hub = sourceHub;
  if (hub == null) return false;
  return hasAvailableBike(hub.locality, hub.id);
}

  Future<void> _proceed() async {
    final source = sourceHub;
    final destination = destinationHub;

    if (source == null || destination == null) {
      _showSnack('Please select source and destination hubs.');
      return;
    }

    if (distanceKm <= 0 || isCalculatingDistance) {
      _showSnack('Please wait for distance calculation.');
      return;
    }

    try {
      final available = await _checkBicycleAvailability();

      if (!mounted) return;

      if (!available) {
        _showSnack('No bicycles available at source hub.');
        return;
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EVMapScreen(
            bookingData: {
              'bookingType': 'hub_to_hub',
              'sourceLocality': source.locality,
              'sourceHub': source.id,
              'sourceHubName': source.name,
              'sourceLat': source.latitude,
              'sourceLon': source.longitude,
              'destLocality': destination.locality,
              'destHub': destination.id,
              'destHubName': destination.name,
              'destLat': destination.latitude,
              'destLon': destination.longitude,
              'distanceKm': distanceKm,
              'estimatedMinutes': estimatedMinutes,
              'extraMinutes': 0,
              'price': price,
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) _showSnack('Could not check bicycle availability: $e');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _onSourceHubChanged(EVHub? value) {
    setState(() {
      sourceHub = value;
      distanceKm = 0;
      estimatedMinutes = 0;
    });
    _calculateDistanceAndPrice();
  }

  void _onDestinationHubChanged(EVHub? value) {
    setState(() {
      destinationHub = value;
      distanceKm = 0;
      estimatedMinutes = 0;
    });
    _calculateDistanceAndPrice();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (isLoadingHubs) {
      return const Center(child: CircularProgressIndicator());
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          _sectionLabel('Source'),
          _hubDropdown(
            label: 'Source Hub',
            value: sourceHub,
            hubs: allHubs.where((hub) => hub.id != destinationHub?.id).toList(),
            onChanged: _onSourceHubChanged,
          ),
          const SizedBox(height: 20),
          _sectionLabel('Destination'),
          _hubDropdown(
            label: 'Destination Hub',
            value: destinationHub,
            hubs: allHubs.where((hub) => hub.id != sourceHub?.id).toList(),
            onChanged: _onDestinationHubChanged,
          ),
          const SizedBox(height: 20),
          if (isCalculatingDistance)
            const _LoadingRow(label: 'Calculating route...')
          else if (distanceKm > 0)
            _TripSummaryCard(
              distanceKm: distanceKm,
              estimatedMinutes: estimatedMinutes,
              price: price,
            ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed:
                distanceKm > 0 && !isCalculatingDistance ? _proceed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'Proceed to Map',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: Color(0xFF2563EB),
          ),
        ),
      );

  Widget _hubDropdown({
    required String label,
    required EVHub? value,
    required List<EVHub> hubs,
    required ValueChanged<EVHub?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value?.id,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: hubs
          .map((hub) => DropdownMenuItem<String>(
                value: hub.id,
                child: Text(
                  hub.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ))
          .toList(),
      onChanged: (id) {
        EVHub? selected;
        for (final hub in hubs) {
          if (hub.id == id) {
            selected = hub;
            break;
          }
        }
        onChanged(selected);
      },
    );
  }
}

// ============================================================
// TAB 2: RENTAL
// ============================================================

class _RentalTab extends StatefulWidget {
  const _RentalTab();

  @override
  State<_RentalTab> createState() => _RentalTabState();
}

class _RentalTabState extends State<_RentalTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const double ratePerMinute = 2.0;

  final DatabaseReference bicyclesRef =
      FirebaseDatabase.instance.ref('bicycles');

  List<EVHub> allHubs = [];

  EVHub? sourceHub;

  bool sameHub = true;
  EVHub? submissionHub;

  DateTime? scheduledDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  double distanceKm = 0;
  bool isLoadingHubs = true;
  bool isCalculatingDistance = false;

  @override
  void initState() {
    super.initState();
    _loadHubs();
  }

  Future<void> _loadHubs() async {
    try {
      final hubs = await EVHubRepository.fetchHubs();
      if (!mounted) return;

      setState(() {
        allHubs = hubs;
        isLoadingHubs = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoadingHubs = false);
      _showSnack('Unable to load EV hubs: $e');
    }
  }

  int _calcDurationMinutes() {
    if (scheduledDate == null || startTime == null || endTime == null) {
      return 0;
    }

    final start = DateTime(
      scheduledDate!.year,
      scheduledDate!.month,
      scheduledDate!.day,
      startTime!.hour,
      startTime!.minute,
    );

    var end = DateTime(
      scheduledDate!.year,
      scheduledDate!.month,
      scheduledDate!.day,
      endTime!.hour,
      endTime!.minute,
    );

    if (end.isBefore(start)) {
      end = end.add(const Duration(days: 1));
    }

    return end.difference(start).inMinutes.clamp(0, 1440);
  }

  int _calcDurationWithEnd(TimeOfDay endTimeValue) {
    if (scheduledDate == null || startTime == null) return 0;

    final start = DateTime(
      scheduledDate!.year,
      scheduledDate!.month,
      scheduledDate!.day,
      startTime!.hour,
      startTime!.minute,
    );

    var end = DateTime(
      scheduledDate!.year,
      scheduledDate!.month,
      scheduledDate!.day,
      endTimeValue.hour,
      endTimeValue.minute,
    );

    if (end.isBefore(start)) {
      end = end.add(const Duration(days: 1));
    }

    return end.difference(start).inMinutes;
  }

  double get rentalPrice {
    final timeCost = _calcDurationMinutes() * ratePerMinute;
    final distanceCost = sameHub ? 0.0 : distanceKm * 5.0;
    return timeCost + distanceCost;
  }

  bool get _canProceed {
    if (sourceHub == null) return false;
    if (scheduledDate == null || startTime == null || endTime == null) {
      return false;
    }
    if (_calcDurationMinutes() <= 0) return false;

    if (!sameHub && submissionHub == null) return false;
    if (!sameHub && isCalculatingDistance) return false;
    if (!sameHub && distanceKm <= 0) return false;

    return true;
  }

  Future<void> _calculateDistanceForDifferentHub() async {
    final source = sourceHub;
    final submission = submissionHub;

    if (sameHub || source == null || submission == null) return;

    if (source.id == submission.id) {
      setState(() {
        distanceKm = 0;
        isCalculatingDistance = false;
      });
      _showSnack('Pickup and submission hubs must be different.');
      return;
    }

    setState(() {
      isCalculatingDistance = true;
      distanceKm = 0;
    });

    try {
      final route = await OrsRouteService.calculateRoute(
        fromLat: source.latitude,
        fromLon: source.longitude,
        toLat: submission.latitude,
        toLon: submission.longitude,
      );

      if (!mounted) return;

      setState(() {
        distanceKm = route.distanceKm;
        isCalculatingDistance = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isCalculatingDistance = false);
      _showSnack('Distance calculation failed: $e');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();

    final picked = await showDatePicker(
      context: context,
      initialDate: scheduledDate ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );

    if (picked != null) {
      setState(() => scheduledDate = picked);
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: startTime ?? TimeOfDay.now(),
    );

    if (picked != null) {
      setState(() {
        startTime = picked;
        endTime = null;
      });
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: endTime ?? TimeOfDay.now(),
    );

    if (picked == null) return;

    final duration = _calcDurationWithEnd(picked);

    if (duration <= 0) {
      _showSnack('Rental duration must be greater than zero.');
      return;
    }

    if (duration > 1440) {
      _showSnack('Maximum rental duration is 24 hours.');
      return;
    }

    setState(() => endTime = picked);
  }

  String _formatDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

Future<bool> hasAvailableBike(String locality, String hubId) async {
  final snapshot =
      await FirebaseDatabase.instance.ref('bicycles/$locality/$hubId').get();

  if (!snapshot.exists || snapshot.value is! Map) return false;

  final bikes = snapshot.value as Map;
  return bikes.values.any((bike) {
    if (bike is! Map) return false;
    final availability = bike['availability'];
    return availability == true || availability == 'yes';
  });
}      

Future<bool> _checkBicycleAvailability() async {
  final hub = sourceHub;
  if (hub == null) return false;
  return hasAvailableBike(hub.locality, hub.id);
}

  Future<void> _proceed() async {
    if (!_canProceed) {
      _showSnack('Please complete all booking details.');
      return;
    }

    final source = sourceHub!;
    final submission = sameHub ? source : submissionHub!;
    final duration = _calcDurationMinutes();

    try {
      final available = await _checkBicycleAvailability();

      if (!mounted) return;

      if (!available) {
        _showSnack('No bicycles available at pickup hub.');
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentPage(
            bookingData: {
              'bookingType': 'rental',
              'sourceLocality': source.locality,
              'sourceHub': source.id,
              'sourceHubName': source.name,
              'sourceLat': source.latitude,
              'sourceLon': source.longitude,
              'submissionLocality': submission.locality,
              'submissionHub': submission.id,
              'submissionHubName': submission.name,
              'submissionLat': submission.latitude,
              'submissionLon': submission.longitude,
              'sameHub': sameHub,
              'scheduledDate': _formatDate(scheduledDate!),
              'startTime': _formatTime(startTime!),
              'endTime': _formatTime(endTime!),
              'durationMinutes': duration,
              'distanceKm': sameHub ? 0.0 : distanceKm,
              'price': rentalPrice,
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) _showSnack('Could not check bicycle availability: $e');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _onSourceHubChanged(EVHub? value) {
    setState(() {
      sourceHub = value;
      distanceKm = 0;
    });

    if (!sameHub && submissionHub != null) {
      _calculateDistanceForDifferentHub();
    }
  }

  void _onSubmissionHubChanged(EVHub? value) {
    setState(() {
      submissionHub = value;
      distanceKm = 0;
    });
    _calculateDistanceForDifferentHub();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (isLoadingHubs) {
      return const Center(child: CircularProgressIndicator());
    }

    final duration = _calcDurationMinutes();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          _sectionLabel('Pickup Hub'),
          _hubDropdown(
            label: 'Pickup Hub',
            value: sourceHub,
            hubs: allHubs.where((hub) => hub.id != submissionHub?.id).toList(),
            onChanged: _onSourceHubChanged,
          ),
          const SizedBox(height: 20),
          Card(
            child: SwitchListTile(
              title: const Text('Return to the same hub'),
              subtitle: Text(
                sameHub
                    ? 'Return the bicycle to the pickup hub'
                    : 'Choose a different submission hub',
              ),
              value: sameHub,
              onChanged: (value) {
                setState(() {
                  sameHub = value;
                  distanceKm = 0;
                  if (value) {
                    submissionHub = null;
                  }
                });
              },
            ),
          ),
          const SizedBox(height: 12),
          if (!sameHub) ...[
            _sectionLabel('Submission Hub'),
            _hubDropdown(
              label: 'Submission Hub',
              value: submissionHub,
              hubs: allHubs.where((hub) => hub.id != sourceHub?.id).toList(),
              onChanged: _onSubmissionHubChanged,
            ),
            const SizedBox(height: 12),
            if (isCalculatingDistance)
              const _LoadingRow(
                label: 'Calculating distance between hubs...',
              )
            else if (distanceKm > 0)
              Text(
                'Drop-off distance: ${distanceKm.toStringAsFixed(2)} km',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
          ],
          const SizedBox(height: 20),
          _sectionLabel('Schedule'),
          _dateTile(),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _timeTile('Start Time', startTime, _pickStartTime),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeTile('End Time', endTime, _pickEndTime),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (duration > 0)
            Text(
              'Duration: ${duration ~/ 60}h ${duration % 60}m',
              style: const TextStyle(
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
          if (duration > 0) ...[
            const SizedBox(height: 12),
            _RentalPriceSummary(
              durationMinutes: duration,
              distanceKm: sameHub ? 0 : distanceKm,
              totalPrice: rentalPrice,
              ratePerMinute: ratePerMinute,
              sameHub: sameHub,
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _canProceed ? _proceed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'Proceed to Payment',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: Color(0xFF2563EB),
          ),
        ),
      );

  Widget _hubDropdown({
    required String label,
    required EVHub? value,
    required List<EVHub> hubs,
    required ValueChanged<EVHub?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value?.id,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: hubs
          .map((hub) => DropdownMenuItem<String>(
                value: hub.id,
                child: Text(
                  hub.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ))
          .toList(),
      onChanged: (id) {
        EVHub? selected;
        for (final hub in hubs) {
          if (hub.id == id) {
            selected = hub;
            break;
          }
        }
        onChanged(selected);
      },
    );
  }

  Widget _dateTile() => InkWell(
        onTap: _pickDate,
        child: InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Scheduled Date',
            border: OutlineInputBorder(),
            suffixIcon: Icon(Icons.calendar_today),
          ),
          child: Text(
            scheduledDate != null
                ? _formatDate(scheduledDate!)
                : 'Tap to select date',
            style: TextStyle(
              color: scheduledDate != null ? Colors.black : Colors.grey,
            ),
          ),
        ),
      );

  Widget _timeTile(String label, TimeOfDay? time, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.access_time),
          ),
          child: Text(
            time != null ? _formatTime(time) : 'Tap to select',
            style: TextStyle(
              color: time != null ? Colors.black : Colors.grey,
            ),
          ),
        ),
      );
}

// ============================================================
// SHARED WIDGETS
// ============================================================

class _LoadingRow extends StatelessWidget {
  final String label;

  const _LoadingRow({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

class _TripSummaryCard extends StatelessWidget {
  final double distanceKm;
  final int estimatedMinutes;
  final double price;

  const _TripSummaryCard({
    required this.distanceKm,
    required this.estimatedMinutes,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Trip Summary',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const Divider(),
            _row(
              Icons.straighten,
              'Distance',
              '${distanceKm.toStringAsFixed(2)} km',
            ),
            _row(
              Icons.timer,
              'Estimated Time',
              '$estimatedMinutes min',
            ),
            _row(
              Icons.currency_rupee,
              'Estimated Price',
              '₹${price.toStringAsFixed(2)}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF2563EB)),
            const SizedBox(width: 8),
            Text('$label: ', style: const TextStyle(color: Colors.grey)),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
}

class _RentalPriceSummary extends StatelessWidget {
  final int durationMinutes;
  final double distanceKm;
  final double totalPrice;
  final double ratePerMinute;
  final bool sameHub;

  const _RentalPriceSummary({
    required this.durationMinutes,
    required this.distanceKm,
    required this.totalPrice,
    required this.ratePerMinute,
    required this.sameHub,
  });

  @override
  Widget build(BuildContext context) {
    final timeCost = durationMinutes * ratePerMinute;
    final distanceCost = sameHub ? 0.0 : distanceKm * 5.0;

    return Card(
      elevation: 2,
      color: const Color(0xFFF0F7FF),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rental Price Breakdown',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const Divider(),
            _row(
              'Time charge',
              '${durationMinutes ~/ 60}h ${durationMinutes % 60}m × '
                  '₹${ratePerMinute.toStringAsFixed(0)}/min',
              '₹${timeCost.toStringAsFixed(2)}',
            ),
            if (!sameHub)
              _row(
                'Drop-off distance',
                '${distanceKm.toStringAsFixed(2)} km × ₹5/km',
                '₹${distanceCost.toStringAsFixed(2)}',
              ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  '₹${totalPrice.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String subtitle, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}