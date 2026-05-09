// lib/screens/select_hospital_screen.dart
// Adds: filter chips (All / Low / Moderate / Busy) next to search bar

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:geolocator/geolocator.dart';
import 'hospital_details_screen.dart';
import '../services/ml_wait_service.dart';

class SelectHospitalScreen extends StatefulWidget {
  const SelectHospitalScreen({super.key});
  @override State<SelectHospitalScreen> createState() => _SelectHospitalScreenState();
}

class _SelectHospitalScreenState extends State<SelectHospitalScreen> {
  List<Map<String, dynamic>> _allHospitals = [];
  List<Map<String, dynamic>> _filtered     = [];
  bool      _loading = true;
  String?   _error;
  Position? _userPosition;
  final _searchCtrl = TextEditingController();
  String _crowdFilter = 'All'; // All / Low / Moderate / Busy / Empty

  final Map<String, Map<String, dynamic>> _live = {};
  final Map<String, StreamSubscription>   _subs = {};

  @override
  void initState() { super.initState(); _loadHospitals(); _searchCtrl.addListener(_applyFilters); }

  @override
  void dispose() { _searchCtrl.dispose(); for (final s in _subs.values) s.cancel(); super.dispose(); }

  void _applyFilters() {
    final q = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filtered = _allHospitals.where((h) {
        final name  = (h['name'] as String).toLowerCase();
        final city  = (h['city'] as String).toLowerCase();
        final matchQ = q.isEmpty || name.contains(q) || city.contains(q);
        final live   = _live[h['id'] as String];
        final crowd  = live?['crowd'] as String? ?? '';
        final matchC = _crowdFilter == 'All' || crowd == _crowdFilter;
        return matchQ && matchC;
      }).toList();
    });
  }

  double _dist(double a, double b, double c, double d) {
    const R = 6371.0;
    final dLat = _r(c-a); final dLon = _r(d-b);
    final x = sin(dLat/2)*sin(dLat/2) + cos(_r(a))*cos(_r(c))*sin(dLon/2)*sin(dLon/2);
    return R * 2 * atan2(sqrt(x), sqrt(1-x));
  }
  double _r(double d) => d * pi / 180;

  Future<Position?> _getLoc() async {
    try {
      LocationPermission p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) { p = await Geolocator.requestPermission(); if (p == LocationPermission.denied) return null; }
      if (p == LocationPermission.deniedForever) return null;
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.low)
          .timeout(const Duration(seconds: 8), onTimeout: () => throw Exception('timeout'));
    } catch (_) { return null; }
  }

  void _subscribeQueue(String id) {
    if (_subs.containsKey(id)) return;
    _subs[id] = FirebaseFirestore.instance.collection('queue')
        .where('hospitalId', isEqualTo: id)
        .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
        .snapshots()
        .listen((snap) async {
          final count = snap.docs.length;
          MlWaitResult? ml;
          try { ml = await MlWaitService.predict(hospitalId: id, queueLength: count); } catch (_) {}
          if (mounted) {
            setState(() {
              _live[id] = {
                'count': count,
                'wait':  ml?.label ?? (count == 0 ? '~8 mins' : null),
                'crowd': count == 0 ? 'Empty' : count <= 3 ? 'Low' : count <= 8 ? 'Moderate' : 'Busy',
                'color': count <= 3 ? const Color(0xFF16A34A) : count <= 8 ? const Color(0xFFF59E0B) : const Color(0xFFDC2626),
              };
            });
            _applyFilters();
          }
        });
  }

  Future<void> _loadHospitals() async {
    try {
      final pos = await _getLoc();
      if (mounted) setState(() => _userPosition = pos);
      final snap = await FirebaseFirestore.instance.collection('hospitals').get();
      final list = <Map<String, dynamic>>[];
      for (final doc in snap.docs) {
        final d = doc.data();
        final name = d['name']?.toString() ?? 'Unknown';
        final lat = double.tryParse(d['latitude']?.toString()  ?? '') ?? 0.0;
        final lon = double.tryParse(d['longitude']?.toString() ?? '') ?? 0.0;
        final initial = name.split(' ').where((w) => w.isNotEmpty).take(3).map((w) => w[0].toUpperCase()).join();
        list.add({
          'id': doc.id, 'name': name, 'initial': initial,
          'city':     d['city']?.toString()     ?? '',
          'phone':    d['phone']?.toString()    ?? '',
          'imageUrl': d['imageUrl']?.toString() ?? '',
          'latitude': lat, 'longitude': lon,
          'dist': (pos != null && lat != 0.0) ? _dist(pos.latitude, pos.longitude, lat, lon) : null,
        });
      }
      list.sort((a, b) => ((a['dist'] as double?) ?? 9999.0).compareTo((b['dist'] as double?) ?? 9999.0));
      if (mounted) setState(() { _allHospitals = list; _filtered = list; _loading = false; });
      for (final h in list) _subscribeQueue(h['id'] as String);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  String _fmtDist(double? km) {
    if (km == null) return '';
    return km < 1 ? '${(km * 1000).toStringAsFixed(0)} m away' : '${km.toStringAsFixed(1)} km away';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(child: Column(children: [

        // ── Header ──────────────────────────────────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              GestureDetector(onTap: () => Navigator.pop(context),
                child: Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(50)),
                    child: const Icon(Icons.arrow_back, size: 24, color: Color(0xFF045167)))),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Select Emergency Room', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
                Text(_userPosition != null ? 'Sorted by distance' : 'Choose a hospital',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
              ])),
            ]),
            const SizedBox(height: 14),

            // ── Search + Filter row ────────────────────────────────────────
            Row(children: [
              // Search bar
              Expanded(child: Container(
                height: 44,
                decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  const Icon(Icons.search, size: 20, color: Color(0xFF9CA3AF)),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(
                    controller: _searchCtrl,
                    decoration: const InputDecoration(
                      border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero,
                      hintText: 'Search hospitals...',
                      hintStyle: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                    ),
                  )),
                  if (_searchCtrl.text.isNotEmpty)
                    GestureDetector(onTap: () { _searchCtrl.clear(); _applyFilters(); },
                        child: const Icon(Icons.close, size: 18, color: Color(0xFF9CA3AF))),
                ]),
              )),
              const SizedBox(width: 10),

              // Filter button
              GestureDetector(
                onTap: () => _showFilterSheet(context),
                child: Container(
                  height: 44, width: 44,
                  decoration: BoxDecoration(
                    color: _crowdFilter == 'All' ? const Color(0xFFF3F4F6) : const Color(0xFF045167),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(alignment: Alignment.center, children: [
                    Icon(Icons.tune_rounded, size: 22,
                        color: _crowdFilter == 'All' ? const Color(0xFF6B7280) : Colors.white),
                    if (_crowdFilter != 'All')
                      Positioned(top: 6, right: 6,
                          child: Container(width: 8, height: 8,
                              decoration: const BoxDecoration(color: Color(0xFFF59E0B), shape: BoxShape.circle))),
                  ]),
                ),
              ),
            ]),

            // Active filter chip
            if (_crowdFilter != 'All') ...[
              const SizedBox(height: 10),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: _filterColor(_crowdFilter).withOpacity(0.12), borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _filterColor(_crowdFilter).withOpacity(0.4))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_crowdFilter, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _filterColor(_crowdFilter))),
                    const SizedBox(width: 6),
                    GestureDetector(onTap: () { setState(() => _crowdFilter = 'All'); _applyFilters(); },
                        child: Icon(Icons.close, size: 14, color: _filterColor(_crowdFilter))),
                  ]),
                ),
                const SizedBox(width: 8),
                Text('${_filtered.length} hospital${_filtered.length == 1 ? '' : 's'}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
              ]),
            ],
          ]),
        ),

        // ── Hospital list ──────────────────────────────────────────────────
        Expanded(child: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF045167)))
            : _error != null
                ? Center(child: Text(_error!, style: const TextStyle(color: Color(0xFFEB5757))))
                : _filtered.isEmpty
                    ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.search_off, size: 48, color: Color(0xFFE5E7EB)),
                        const SizedBox(height: 12),
                        Text(_crowdFilter != 'All'
                            ? 'No $_crowdFilter hospitals right now'
                            : 'No hospitals found',
                            style: const TextStyle(color: Color(0xFF6B7280))),
                        if (_crowdFilter != 'All') ...[
                          const SizedBox(height: 8),
                          TextButton(onPressed: () { setState(() => _crowdFilter = 'All'); _applyFilters(); },
                              child: const Text('Show all hospitals')),
                        ],
                      ]))
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: _filtered.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          if (i == _filtered.length) return _helpBox();
                          final h    = _filtered[i];
                          final id   = h['id'] as String;
                          final live = _live[id];
                          return _HospCard(
                            name:     h['name']     as String,
                            initial:  h['initial']  as String,
                            city:     h['city']     as String,
                            phone:    h['phone']    as String,
                            imageUrl: h['imageUrl'] as String,
                            distance: _fmtDist(h['dist'] as double?),
                            count:    live?['count'] as int?    ?? 0,
                            crowd:    live?['crowd'] as String? ?? '',
                            clr:      live?['color'] as Color?  ?? const Color(0xFF16A34A),
                            wait:     live?['wait']  as String?,
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HospitalDetailsScreen(
                              hospitalName: h['name'] as String, hospitalShortName: h['initial'] as String,
                              hospitalId: id, imageUrl: h['imageUrl'] as String,
                              latitude: h['latitude'] as double, longitude: h['longitude'] as double,
                              phone: h['phone'] as String,
                            ))),
                          );
                        },
                      )),
      ])),
    );
  }

  Color _filterColor(String f) => f == 'Low' || f == 'Empty'
      ? const Color(0xFF16A34A) : f == 'Moderate' ? const Color(0xFFF59E0B) : const Color(0xFFDC2626);

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Text('Filter by Crowd Level', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
              const Spacer(),
              if (_crowdFilter != 'All')
                TextButton(onPressed: () { setState(() => _crowdFilter = 'All'); _applyFilters(); Navigator.pop(ctx); },
                    child: const Text('Reset', style: TextStyle(color: Color(0xFF045167)))),
            ]),
            const SizedBox(height: 20),
            ...['All', 'Empty', 'Low', 'Moderate', 'Busy'].map((f) {
              final selected = _crowdFilter == f;
              final color    = f == 'All' ? const Color(0xFF045167) : _filterColor(f);
              return GestureDetector(
                onTap: () { setState(() => _crowdFilter = f); _applyFilters(); Navigator.pop(ctx); },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: selected ? color.withOpacity(0.1) : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? color : const Color(0xFFE5E7EB), width: selected ? 2 : 1),
                  ),
                  child: Row(children: [
                    if (f != 'All') Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                    if (f != 'All') const SizedBox(width: 12),
                    if (f == 'All') const Icon(Icons.grid_view_rounded, size: 18, color: Color(0xFF045167)),
                    if (f == 'All') const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: selected ? color : const Color(0xFF374151))),
                      Text(_filterSubtitle(f), style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
                    ])),
                    if (selected) Icon(Icons.check_circle_rounded, color: color, size: 20),
                  ]),
                ),
              );
            }),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  String _filterSubtitle(String f) => switch (f) {
    'All'      => 'Show all hospitals',
    'Empty'    => 'No patients currently waiting',
    'Low'      => '1–3 patients in queue',
    'Moderate' => '4–8 patients in queue',
    'Busy'     => '9+ patients in queue',
    _          => '',
  };

  Widget _helpBox() => Container(
    margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12),
        border: const Border(left: BorderSide(color: Color(0xFF045167), width: 4))),
    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Need Help?', style: TextStyle(fontSize: 14, color: Color(0xFF045167), fontWeight: FontWeight.w600)),
      SizedBox(height: 4),
      Text("Select the closest hospital. You'll complete a quick triage before booking.", style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
    ]),
  );
}

class _HospCard extends StatelessWidget {
  final String name, initial, city, phone, imageUrl, distance;
  final int count; final String crowd; final Color clr; final String? wait;
  final VoidCallback onTap;
  const _HospCard({required this.name, required this.initial, required this.city, required this.phone, required this.imageUrl, required this.distance, required this.count, required this.crowd, required this.clr, required this.onTap, this.wait});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white, borderRadius: BorderRadius.circular(16), elevation: 2,
    shadowColor: Colors.black.withOpacity(0.07),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16),
      child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
        _Avatar(imageUrl: imageUrl, initial: initial, size: 54),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF045167)), maxLines: 2, overflow: TextOverflow.ellipsis),
          if (city.isNotEmpty) ...[const SizedBox(height: 3), Text(city, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)))],
          if (distance.isNotEmpty) ...[const SizedBox(height: 3), Row(children: [const Icon(Icons.location_on, size: 12, color: Color(0xFF045167)), const SizedBox(width: 2), Text(distance, style: const TextStyle(fontSize: 12, color: Color(0xFF045167), fontWeight: FontWeight.w500))])],
          if (phone.isNotEmpty) ...[const SizedBox(height: 3), Row(children: [const Icon(Icons.phone, size: 12, color: Color(0xFF9CA3AF)), const SizedBox(width: 4), Text(phone, style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)))])],
          const SizedBox(height: 10),
          Row(children: [
            if (crowd.isNotEmpty)
              _Badge(color: clr, child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: clr, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text(crowd, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: clr)),
                if (count > 0) ...[const SizedBox(width: 4), Text('· $count', style: TextStyle(fontSize: 11, color: clr.withOpacity(0.8)))],
              ]))
            else
              _Badge(color: const Color(0xFF9CA3AF), isLoading: true, child: const Text('...', style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)))),
            const SizedBox(width: 8),
            if (wait != null)
              _Badge(color: const Color(0xFF1565C0), child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF1565C0)),
                const SizedBox(width: 4),
                Text(wait!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1565C0))),
              ]))
            else if (crowd.isNotEmpty)
              _Badge(color: const Color(0xFF9CA3AF), isLoading: true, child: const Text('Est. wait...', style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)))),
          ]),
        ])),
        const Icon(Icons.chevron_right, size: 24, color: Color(0xFF045167)),
      ])),
    ),
  );
}

class _Badge extends StatelessWidget {
  final Color color; final Widget child; final bool isLoading;
  const _Badge({required this.color, required this.child, this.isLoading = false});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: color.withOpacity(isLoading ? 0.06 : 0.12), borderRadius: BorderRadius.circular(20)),
    child: isLoading ? Row(mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5, color: color)), const SizedBox(width: 5), child]) : child,
  );
}

class _Avatar extends StatelessWidget {
  final String imageUrl, initial; final double size;
  const _Avatar({required this.imageUrl, required this.initial, required this.size});
  @override Widget build(BuildContext context) {
    if (imageUrl.isNotEmpty) return Container(width: size, height: size,
      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE5E7EB))),
      child: ClipOval(child: Padding(padding: const EdgeInsets.all(4), child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain, placeholder: (_, __) => _ini(), errorWidget: (_, __, ___) => _ini()))));
    return _ini();
  }
  Widget _ini() => Container(width: size, height: size,
    decoration: BoxDecoration(color: const Color(0xFF045167).withOpacity(0.1), shape: BoxShape.circle),
    child: Center(child: Text(initial, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF045167)))));
}