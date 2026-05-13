// lib/screens/home_page.dart
// Changes from your current version:
//  • _HospitalCard now shows live queue count + ML wait badge
//  • _HospitalListSectionState streams queue counts for all hospitals
//  • Crowd color badge (green/orange/red) on each card
//  • FIX: _getLocation now requests fresh position instead of returning stale cache

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:geolocator/geolocator.dart';
import '../constants/app_colors.dart';
import '../data/mock_data.dart';
import 'notifications/notification_page.dart';
import 'select_hospital_screen.dart';
import 'hospital_details_screen.dart';
import 'main_navigation.dart';
import 'medical_profile_page.dart';
import '../services/ml_wait_service.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Column(children: [
          Expanded(child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _TopSection(),
              const SizedBox(height: 24),
              _QuickActionsSection(context),
              const SizedBox(height: 24),
              const _HospitalListSection(),
              const SizedBox(height: 24),
            ]),
          )),
        ]),
      ),
    );
  }
}

// ── Top section (unchanged from your version) ─────────────────────────────────
class _TopSection extends StatefulWidget {
  @override State<_TopSection> createState() => _TopSectionState();
}

class _TopSectionState extends State<_TopSection> {
  Stream<String>? _nameStream;
  Stream<int>?   _unreadStream;

  @override
  void initState() {
    super.initState();
    _setupNameStream();
    _setupUnreadStream();
  }

  void _setupNameStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _nameStream = FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots()
        .map((snap) => snap.data()?['fullName']?.toString() ?? '');
  }

  void _setupUnreadStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _unreadStream = FirebaseFirestore.instance.collection('users').doc(user.uid)
        .collection('notifications').where('read', isEqualTo: false).snapshots()
        .map((snap) => snap.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity, padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
          StreamBuilder<String>(
            stream: _nameStream,
            builder: (context, snap) {
              final name = snap.data ?? '';
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Hello,', style: TextStyle(fontSize: 14, color: AppColors.textGray)),
                Text(name.isEmpty ? '...' : name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
              ]);
            },
          ),
          StreamBuilder<int>(
            stream: _unreadStream,
            builder: (context, snap) {
              final unread = snap.data ?? 0;
              return GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationPage())),
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(width: 40, height: 40, decoration: const BoxDecoration(color: AppColors.gray100, shape: BoxShape.circle),
                      child: const Icon(Icons.notifications_none, size: 24, color: AppColors.primaryTeal)),
                  if (unread > 0) Positioned(top: 0, right: 0,
                      child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.triageRed, shape: BoxShape.circle))),
                ]),
              );
            },
          ),
        ]),
        const SizedBox(height: 16),
        _HospitalSearchDropdown(),
      ]),
    );
  }
}

// ── Quick actions (unchanged) ─────────────────────────────────────────────────
class _QuickActionsSection extends StatelessWidget {
  final BuildContext context;
  const _QuickActionsSection(this.context);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Quick Actions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
        const SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 1.05,
          children: [
            GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SelectHospitalScreen())),
                child: _QuickActionCard(label: 'Book Queue', icon: Icons.queue_play_next, bgColor: AppColors.cyan.withOpacity(0.1), iconColor: AppColors.cyan)),
            GestureDetector(onTap: () => _showAmbulanceConfirmationDialog(context),
                child: _QuickActionCard(label: 'Request Ambulance', icon: Icons.emergency, bgColor: AppColors.triageRed.withOpacity(0.1), iconColor: AppColors.triageRed)),
            GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MedicalProfilePage())),
                child: _QuickActionCard(label: 'Medical Profile', icon: Icons.medical_services, bgColor: AppColors.success.withOpacity(0.1), iconColor: AppColors.success)),
            GestureDetector(onTap: () => MainNavigationState.of(context)?.goToTab(2),
                child: _QuickActionCard(label: 'View History', icon: Icons.history, bgColor: AppColors.triageOrange.withOpacity(0.1), iconColor: AppColors.triageOrange)),
          ],
        ),
      ]),
    );
  }
}

// ── Hospital list with live ML badges ─────────────────────────────────────────
class _HospitalListSection extends StatefulWidget {
  const _HospitalListSection();
  @override State<_HospitalListSection> createState() => _HospitalListSectionState();
}

class _HospitalListSectionState extends State<_HospitalListSection> {
  Position? _userPosition;
  List<Map<String, dynamic>> _hospitals = [];
  bool _loading = true;
  String? _error;
  Timer? _locationTimer;

  // Cache: hospitalId → {queueCount, mlWait, crowdLevel, lastFetched}
  final Map<String, Map<String, dynamic>> _mlCache = {};
  // Firestore queue stream subscriptions per hospital
  final Map<String, StreamSubscription> _queueSubs = {};

  @override
  void initState() { super.initState(); _initLocationAndHospitals(); }

  @override
  void dispose() {
    _locationTimer?.cancel();
    for (final sub in _queueSubs.values) sub.cancel();
    super.dispose();
  }

  double _calcDistance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371.0;
    final dLat = _toRad(lat2 - lat1); final dLon = _toRad(lon2 - lon1);
    final a = sin(dLat/2)*sin(dLat/2) + cos(_toRad(lat1))*cos(_toRad(lat2))*sin(dLon/2)*sin(dLon/2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a));
  }
  double _toRad(double deg) => deg * pi / 180;

  // ── FIX: Always request fresh position; fall back to cache only on failure ──
  Future<Position?> _getLocation() async {
    try {
      LocationPermission p = await Geolocator.checkPermission();
      // DEBUG - remove after confirming location works
      print('🔑 Location permission: $p');
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
        print('🔑 After request: $p');
        if (p == LocationPermission.denied) {
          print('❌ Permission denied by user');
          return null;
        }
      }
      if (p == LocationPermission.deniedForever) {
        print('❌ Permission denied forever');
        return null;
      }

      // Check if location service is enabled
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      print('📡 Location service enabled: $serviceEnabled');
      if (!serviceEnabled) return null;

      // Request a fresh position directly — avoids stale emulator cache
      print('⏳ Requesting getCurrentPosition...');
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
      ).timeout(
        const Duration(seconds: 8),
        onTimeout: () => throw Exception('timeout'),
      );
      print('✅ Got position: \${pos.latitude}, \${pos.longitude}');
      return pos;
    } catch (e) {
      // DEBUG - remove after confirming location works
      print('❌ Location error: \$e');
      // Only fall back to last known position if fresh request fails
      final last = await Geolocator.getLastKnownPosition();
      print('🔄 Last known: \${last?.latitude}, \${last?.longitude}');
      return last;
    }
  }

  // ── Subscribe to queue stream for a hospital ──────────────────────────────
  void _subscribeToHospitalQueue(String hospitalId) {
    if (_queueSubs.containsKey(hospitalId)) return;
    final sub = FirebaseFirestore.instance.collection('queue')
        .where('hospitalId', isEqualTo: hospitalId)
        .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
        .snapshots()
        .listen((snap) async {
          final count = snap.docs.length;
          // Fetch ML prediction for this count
          final ml = await MlWaitService.predict(hospitalId: hospitalId, queueLength: count);
          if (mounted) {
            setState(() {
              _mlCache[hospitalId] = {
                'queueCount': count,
                'mlWait':     ml?.label ?? (count == 0 ? '~5 mins' : null),
                'crowdLevel': count == 0 ? 'Empty' : count <= 3 ? 'Low' : count <= 8 ? 'Moderate' : 'Busy',
                'crowdColor': count == 0 || count <= 3 ? const Color(0xFF16A34A) : count <= 8 ? const Color(0xFFF59E0B) : const Color(0xFFDC2626),
              };
            });
          }
        });
    _queueSubs[hospitalId] = sub;
  }

  Future<void> _fetchAndSort(Position? position) async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('hospitals').get();
      final List<Map<String, dynamic>> list = [];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final name     = data['name']?.toString()     ?? 'Unknown';
        final city     = data['city']?.toString()     ?? '';
        final imageUrl = data['imageUrl']?.toString() ?? '';
        final lat = double.tryParse(data['latitude']?.toString()  ?? '') ?? 0.0;
        final lon = double.tryParse(data['longitude']?.toString() ?? '') ?? 0.0;
        double? distanceKm;
        if (position != null && lat != 0.0 && lon != 0.0) {
          distanceKm = _calcDistance(position.latitude, position.longitude, lat, lon);
          // DEBUG - remove after confirming distance works
          print('🏥 $name → ${distanceKm.toStringAsFixed(2)} km (lat=$lat, lon=$lon)');
        } else {
          // DEBUG - remove after confirming distance works
          print('⚠️ Skipping distance for $name — position=$position, lat=$lat, lon=$lon');
        }
        final initial = name.split(' ').where((w) => w.isNotEmpty).take(3).map((w) => w[0].toUpperCase()).join();
        list.add({'id': doc.id, 'name': name, 'initial': initial, 'city': city, 'imageUrl': imageUrl,
          'distanceKm': distanceKm, 'latitude': lat, 'longitude': lon, 'phone': data['phone']?.toString() ?? ''});
      }
      list.sort((a, b) {
        final da = a['distanceKm'] as double? ?? double.infinity;
        final db = b['distanceKm'] as double? ?? double.infinity;
        return da.compareTo(db);
      });
      final top4 = list.take(4).toList();
      if (mounted) setState(() { _hospitals = top4; _loading = false; });
      // Subscribe to queue streams for all visible hospitals
      for (final h in top4) {
        _subscribeToHospitalQueue(h['id'] as String);
      }
    } catch (e) {
      if (mounted) setState(() { _error = 'Failed to load hospitals'; _loading = false; });
    }
  }

  Future<void> _initLocationAndHospitals() async {
    final position = await _getLocation();
    // DEBUG - remove after confirming location works
    print('📍 Position: ${position?.latitude}, ${position?.longitude}');
    if (mounted) setState(() => _userPosition = position);
    await _fetchAndSort(position);
    _locationTimer = Timer.periodic(const Duration(minutes: 1), (_) async {
      final newPos = await _getLocation();
      if (newPos != null && mounted) { setState(() => _userPosition = newPos); await _fetchAndSort(newPos); }
    });
  }

  String _formatDistance(double? km) {
    if (km == null) return '';
    if (km < 1) return '${(km * 1000).toStringAsFixed(0)} m away';
    return '${km.toStringAsFixed(1)} km away';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('Nearby Hospitals', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
          const SizedBox(width: 8),
          if (_userPosition != null) Icon(Icons.gps_fixed, size: 16, color: AppColors.primaryTeal.withOpacity(0.7)),
        ]),
        const SizedBox(height: 16),
        if (_loading)
          const Center(child: Padding(padding: EdgeInsets.symmetric(vertical: 32), child: CircularProgressIndicator()))
        else if (_error != null)
          Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 32), child: Text(_error!, style: const TextStyle(color: AppColors.textGray))))
        else if (_hospitals.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Text('No hospitals found', style: TextStyle(color: AppColors.textGray))))
        else
          Column(children: _hospitals.map((h) {
            final id       = h['id'] as String;
            final cache    = _mlCache[id];
            final mlWait   = cache?['mlWait']    as String?;
            final crowd    = cache?['crowdLevel'] as String? ?? '';
            final crowdClr = cache?['crowdColor'] as Color?  ?? const Color(0xFF16A34A);
            final qCount   = cache?['queueCount'] as int?    ?? 0;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HospitalCard(
                name: h['name'] as String, initial: h['initial'] as String,
                city: h['city'] as String, imageUrl: h['imageUrl'] as String,
                distance: _formatDistance(h['distanceKm'] as double?),
                mlWait: mlWait, crowdLevel: crowd, crowdColor: crowdClr, queueCount: qCount,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HospitalDetailsScreen(
                  hospitalName: h['name'] as String, hospitalShortName: h['initial'] as String,
                  hospitalId: id, imageUrl: h['imageUrl'] as String,
                  latitude: h['latitude'] as double, longitude: h['longitude'] as double,
                  phone: h['phone'] as String,
                ))),
              ),
            );
          }).toList()),
      ]),
    );
  }
}

// ── Hospital card with ML badge ───────────────────────────────────────────────
class _HospitalCard extends StatelessWidget {
  final String name, initial, city, imageUrl, distance;
  final String? mlWait;
  final String crowdLevel;
  final Color crowdColor;
  final int queueCount;
  final VoidCallback onTap;

  const _HospitalCard({
    required this.name, required this.initial, required this.city,
    required this.imageUrl, required this.distance, required this.onTap,
    this.mlWait, this.crowdLevel = '', required this.crowdColor, this.queueCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white, borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 2))]),
          child: Row(children: [
            _HospitalAvatar(imageUrl: imageUrl, initial: initial, size: 48),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.primaryTeal), maxLines: 2, overflow: TextOverflow.ellipsis),
              if (city.isNotEmpty) ...[const SizedBox(height: 2), Text(city, style: const TextStyle(fontSize: 13, color: AppColors.textGray))],
              if (distance.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(children: [Icon(Icons.location_on, size: 13, color: AppColors.primaryTeal.withOpacity(0.7)), const SizedBox(width: 2),
                  Text(distance, style: TextStyle(fontSize: 13, color: AppColors.primaryTeal.withOpacity(0.8), fontWeight: FontWeight.w500))]),
              ],
              const SizedBox(height: 8),
              // ── ML wait + crowd badges ──────────────────────────────────
              Row(children: [
                // Crowd level badge
                if (crowdLevel.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: crowdColor.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 6, height: 6, decoration: BoxDecoration(color: crowdColor, shape: BoxShape.circle)),
                      const SizedBox(width: 4),
                      Text(crowdLevel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: crowdColor)),
                    ]),
                  ),
                const SizedBox(width: 6),
                // ML wait badge
                if (mlWait != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.access_time_rounded, size: 11, color: Color(0xFF1565C0)),
                      const SizedBox(width: 3),
                      Text(mlWait!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1565C0))),
                    ]),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(20)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 8, height: 8, child: CircularProgressIndicator(strokeWidth: 1.5, color: Color(0xFF9CA3AF))),
                      SizedBox(width: 4),
                      Text('Loading...', style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
                    ]),
                  ),
              ]),
            ])),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios, size: 18, color: AppColors.gray400),
          ]),
        ),
      ),
    );
  }
}

// ── (All other widgets below are identical to your current version) ────────────

class _QuickActionCard extends StatelessWidget {
  final String label; final IconData icon; final Color bgColor, iconColor;
  const _QuickActionCard({required this.label, required this.icon, required this.bgColor, required this.iconColor});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 2))]),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 56, height: 56, decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle), child: Icon(icon, size: 28, color: iconColor)),
      const SizedBox(height: 12),
      Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.primaryTeal), textAlign: TextAlign.center),
    ]),
  );
}

class _HospitalAvatar extends StatelessWidget {
  final String imageUrl, initial; final double size;
  const _HospitalAvatar({required this.imageUrl, required this.initial, required this.size});
  @override Widget build(BuildContext context) {
    if (imageUrl.isNotEmpty) {
      return Container(width: size, height: size, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE5E7EB), width: 1)),
        child: ClipOval(child: Padding(padding: const EdgeInsets.all(4), child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain, placeholder: (_, __) => _initials(), errorWidget: (_, __, ___) => _initials()))));
    }
    return _initials();
  }
  Widget _initials() => Container(width: size, height: size, decoration: BoxDecoration(color: AppColors.primaryTeal.withOpacity(0.1), shape: BoxShape.circle),
      child: Center(child: Text(initial, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryTeal))));
}

void _showAmbulanceConfirmationDialog(BuildContext context) {
  showDialog(context: context, builder: (ctx) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Container(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 80, height: 80, decoration: BoxDecoration(color: AppColors.triageRed.withOpacity(0.1), shape: BoxShape.circle), child: const Icon(Icons.emergency, size: 40, color: AppColors.triageRed)),
      const SizedBox(height: 20),
      const Text('Request Emergency Ambulance?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.primaryTeal), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12)),
          child: const Text('This service is for life-threatening emergencies only', style: TextStyle(fontSize: 14, color: Color(0xFF92400E)), textAlign: TextAlign.center)),
      const SizedBox(height: 20),
      Row(children: [const Icon(Icons.location_on, size: 20, color: AppColors.textGray), const SizedBox(width: 8), const Expanded(child: Text('Current location detected', style: TextStyle(fontSize: 14, color: AppColors.textGray)))]),
      const SizedBox(height: 12),
      Row(children: [const Icon(Icons.timer, size: 20, color: AppColors.textGray), const SizedBox(width: 8), const Expanded(child: Text('Estimated arrival: 8-12 minutes', style: TextStyle(fontSize: 14, color: AppColors.textGray)))]),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx), style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.borderGray), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 16)), child: const Text('Cancel', style: TextStyle(fontSize: 16, color: AppColors.textGray)))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(onPressed: () { Navigator.pop(ctx); _showAmbulanceDispatchedDialog(context); }, style: ElevatedButton.styleFrom(backgroundColor: AppColors.triageRed, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 16)), child: const Text('Confirm Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)))),
      ]),
    ])),
  ));
}

void _showAmbulanceDispatchedDialog(BuildContext context) {
  showDialog(context: context, barrierDismissible: false, builder: (ctx) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Container(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 80, height: 80, decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), shape: BoxShape.circle), child: const Icon(Icons.check_circle, size: 40, color: AppColors.success)),
      const SizedBox(height: 20),
      const Text('Ambulance Dispatched', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.primaryTeal), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      const Text('ETA: 10 minutes', style: TextStyle(fontSize: 16, color: AppColors.textGray), textAlign: TextAlign.center),
      const SizedBox(height: 20),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: AppColors.gray100, borderRadius: BorderRadius.circular(12)),
          child: const Column(children: [Text('Emergency Hotline', style: TextStyle(fontSize: 12, color: AppColors.textGray)), SizedBox(height: 4), Text('997', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primaryTeal))])),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: () => Navigator.pop(ctx), style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryTeal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('OK', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)))),
    ])),
  ));
}

class _HospitalSearchDropdown extends StatefulWidget {
  @override State<_HospitalSearchDropdown> createState() => _HospitalSearchDropdownState();
}

class _HospitalSearchDropdownState extends State<_HospitalSearchDropdown> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  List<Map<String, dynamic>> _allHospitals = [];
  List<Map<String, dynamic>> _filteredHospitals = [];
  bool _isLoading = true;
  bool _showDropdown = false;

  @override
  void initState() {
    super.initState();
    _loadHospitals();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && mounted) Future.delayed(const Duration(milliseconds: 150), () { if (mounted) setState(() => _showDropdown = false); });
    });
  }

  @override
  void dispose() { _searchController.dispose(); _focusNode.dispose(); super.dispose(); }

  Future<void> _loadHospitals() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('hospitals').get();
      final list = snapshot.docs.map((doc) {
        final data = doc.data();
        final name = data['name']?.toString() ?? 'Unknown';
        final branch = data['branch']?.toString() ?? '';
        final city = data['city']?.toString() ?? '';
        final imageUrl = data['imageUrl']?.toString() ?? '';
        final phone = data['phone']?.toString() ?? '';
        final initial = name.split(' ').where((w) => w.isNotEmpty).take(3).map((w) => w[0].toUpperCase()).join();
        return {'id': doc.id, 'name': name, 'branch': branch, 'displayName': branch.isNotEmpty ? '$name - $branch' : name,
          'city': city, 'imageUrl': imageUrl, 'phone': phone, 'initial': initial,
          'latitude': double.tryParse(data['latitude']?.toString() ?? '') ?? 0.0,
          'longitude': double.tryParse(data['longitude']?.toString() ?? '') ?? 0.0};
      }).toList();
      if (mounted) setState(() { _allHospitals = list; _isLoading = false; });
    } catch (e) { if (mounted) setState(() => _isLoading = false); }
  }

  bool _matches(Map<String, dynamic> h, String query) {
    if (query.trim().isEmpty) return false;
    final q = query.trim().toLowerCase();
    final name = (h['name'] as String).toLowerCase(); final branch = (h['branch'] as String).toLowerCase();
    final city = (h['city'] as String).toLowerCase(); final initial = (h['initial'] as String).toLowerCase();
    final displayName = (h['displayName'] as String).toLowerCase();
    if (name.contains(q) || branch.contains(q) || city.contains(q) || displayName.contains(q)) return true;
    if (initial.startsWith(q) || initial.contains(q)) return true;
    String norm(String s) => s.replaceAll(RegExp(r'\s+'), '').replaceAll('-', '').replaceAll('_', '').replaceAll('ال', '').replaceAll('al', '');
    final nq = norm(q);
    if (nq.length >= 2 && (norm(name).contains(nq) || norm(branch).contains(nq) || norm(city).contains(nq))) return true;
    final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 2).toList();
    if (words.length > 1) { final corpus = '$name $branch $city'.split(RegExp(r'\s+')); return words.every((w) => corpus.any((c) => c.contains(w) || c.startsWith(w))); }
    return false;
  }

  void _onSearch(String query) {
    if (query.trim().isEmpty) { setState(() { _filteredHospitals = []; _showDropdown = false; }); return; }
    setState(() { _filteredHospitals = _allHospitals.where((h) => _matches(h, query)).toList(); _showDropdown = true; });
  }

  void _onSelect(Map<String, dynamic> h) {
    _searchController.clear(); setState(() { _filteredHospitals = []; _showDropdown = false; }); _focusNode.unfocus();
    Navigator.push(context, MaterialPageRoute(builder: (_) => HospitalDetailsScreen(
      hospitalName: h['name'] as String, hospitalShortName: h['initial'] as String, hospitalId: h['id'] as String,
      imageUrl: h['imageUrl'] as String, latitude: (h['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (h['longitude'] as num?)?.toDouble() ?? 0.0, phone: h['phone'] as String)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(height: 48, decoration: BoxDecoration(color: AppColors.gray100, borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          const Icon(Icons.search, size: 20, color: AppColors.gray400), const SizedBox(width: 8),
          Expanded(child: TextField(controller: _searchController, focusNode: _focusNode, onChanged: _onSearch,
              decoration: const InputDecoration(border: InputBorder.none, hintText: 'Search Hospital...', hintStyle: TextStyle(fontSize: 16, color: AppColors.gray400), isDense: true, contentPadding: EdgeInsets.zero))),
          if (_isLoading) const Padding(padding: EdgeInsets.only(left: 8), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))),
          if (_searchController.text.isNotEmpty && !_isLoading) GestureDetector(onTap: () { _searchController.clear(); _onSearch(''); }, child: const Icon(Icons.close, size: 18, color: AppColors.gray400)),
        ])),
      if (_showDropdown && _filteredHospitals.isNotEmpty)
        Container(margin: const EdgeInsets.only(top: 8), constraints: const BoxConstraints(maxHeight: 280),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 12, offset: const Offset(0, 4))]),
          child: ListView.separated(shrinkWrap: true, padding: EdgeInsets.zero, itemCount: _filteredHospitals.length,
            separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.gray100),
            itemBuilder: (_, i) { final h = _filteredHospitals[i]; return _SearchResultItem(name: h['name'] as String, branch: h['branch'] as String, city: h['city'] as String, initial: h['initial'] as String, imageUrl: h['imageUrl'] as String, onTap: () => _onSelect(h)); })),
      if (_showDropdown && _filteredHospitals.isEmpty && _searchController.text.trim().isNotEmpty)
        Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFECACA))),
          child: const Row(children: [Icon(Icons.search_off, size: 20, color: Color(0xFFDC2626)), SizedBox(width: 12), Expanded(child: Text("Sorry, we don't have this hospital currently.", style: TextStyle(fontSize: 14, color: Color(0xFFDC2626))))])),
    ]);
  }
}

class _SearchResultItem extends StatelessWidget {
  final String name, branch, city, initial, imageUrl; final VoidCallback onTap;
  const _SearchResultItem({required this.name, required this.branch, required this.city, required this.initial, required this.imageUrl, required this.onTap});
  @override Widget build(BuildContext context) => Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(children: [
      _HospitalAvatar(imageUrl: imageUrl, initial: initial, size: 40), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(branch.isNotEmpty ? '$name - $branch' : name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primaryTeal), maxLines: 1, overflow: TextOverflow.ellipsis),
        if (city.isNotEmpty) ...[const SizedBox(height: 2), Text(city, style: const TextStyle(fontSize: 12, color: AppColors.textGray))],
      ])),
      const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.gray400),
    ]))));
}