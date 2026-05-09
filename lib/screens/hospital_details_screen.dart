// lib/screens/hospital_details_screen.dart
// Fix: ML prediction now uses the AVERAGE pain score from active queue docs
// instead of always defaulting to painScore=5.
// This makes the prediction change realistically as real patients with
// different pain levels book.

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'pre_triage_form_screen.dart';
import '../services/ml_wait_service.dart';

class HospitalDetailsScreen extends StatelessWidget {
  final String hospitalName;
  final String hospitalShortName;
  final String hospitalId;
  final String imageUrl;
  final double latitude;
  final double longitude;
  final String phone;

  const HospitalDetailsScreen({
    super.key,
    required this.hospitalName,
    required this.hospitalShortName,
    required this.hospitalId,
    this.imageUrl  = '',
    this.latitude  = 0.0,
    this.longitude = 0.0,
    this.phone     = '',
  });

  Future<void> _openMaps() async {
    final Uri uri;
    if (latitude != 0.0 && longitude != 0.0) {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$latitude,$longitude&query_place_id=$hospitalName');
    } else {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(hospitalName)}');
    }
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callPhone(String number) async {
    if (number.isEmpty || number == 'N/A') return;
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  // ── Compute average pain score from active queue docs ─────────────────────
  // This makes the ML prediction realistic: a busy queue with high-pain
  // patients will show a longer wait than an empty/low-pain queue.
  static int _avgPainScore(List<QueryDocumentSnapshot> docs) {
    if (docs.isEmpty) return 5;
    int total = 0;
    for (final doc in docs) {
      final data  = doc.data() as Map<String, dynamic>;
      final pain  = data['painLevel'];
      int score   = 5;
      if (pain is int)    score = pain.clamp(1, 10);
      if (pain is double) score = pain.toInt().clamp(1, 10);
      total += score;
    }
    return (total / docs.length).round().clamp(1, 10);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(child: Column(children: [
        // App bar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(50)),
                  child: const Icon(Icons.arrow_back, size: 22, color: Color(0xFF045167))),
            ),
            const SizedBox(width: 14),
            const Text('Hospital Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
          ]),
        ),

        Expanded(child: SingleChildScrollView(child: Column(children: [
          // Hero
          Container(
            color: Colors.white, width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: Column(children: [
              Container(
                width: 108, height: 108,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 4))]),
                child: ClipOval(child: imageUrl.isNotEmpty
                    ? Padding(padding: const EdgeInsets.all(14),
                        child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain,
                            placeholder: (_, __) => _logoFallback(), errorWidget: (_, __, ___) => _logoFallback()))
                    : _logoFallback()),
              ),
              const SizedBox(height: 14),
              Text(hospitalName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF045167)), textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xFFE8F5F3), borderRadius: BorderRadius.circular(20)),
                child: const Text('Emergency Department', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
              ),
            ]),
          ),
          const SizedBox(height: 14),

          // ── Live queue stream ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('queue')
                  .where('hospitalId', isEqualTo: hospitalId)
                  .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
                  .snapshots(),
              builder: (context, snap) {
                final docs       = snap.data?.docs ?? [];
                final count      = docs.length;
                final crowdColor = count == 0 || count <= 3
                    ? const Color(0xFF16A34A)
                    : count <= 8 ? const Color(0xFFF59E0B) : const Color(0xFFDC2626);
                final crowdLabel  = count == 0 ? 'Empty' : count <= 3 ? 'Low' : count <= 8 ? 'Moderate' : 'Busy';
                final crowdDetail = count == 0 ? 'No one waiting' : '$crowdLabel ($count patients)';

                // ── Use real avg pain score from queue docs ────────────────
                // Key includes both count AND avg pain score so ML re-runs
                // when either changes (new patient with different pain level)
                final avgPain = _avgPainScore(docs);

                return FutureBuilder<MlWaitResult?>(
                  key: ValueKey('ml_${hospitalId}_${count}_$avgPain'),
                  future: MlWaitService.predict(
                    hospitalId:  hospitalId,
                    queueLength: count,
                    painScore:   avgPain,   // ← FIX: real pain, not default 5
                  ),
                  builder: (context, mlSnap) {
                    final ml        = mlSnap.data;
                    final mlLoading = mlSnap.connectionState == ConnectionState.waiting;
                    final mlLabel   = ml?.label ?? (mlLoading ? '...' : '—');

                    return Column(children: [
                      // Stat pills
                      Row(children: [
                        Expanded(child: _StatPill(
                          icon: Icons.people_alt_outlined, iconColor: crowdColor,
                          label: 'In Queue', value: '$count', sub: crowdLabel, subColor: crowdColor,
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _StatPill(
                          icon: Icons.access_time_rounded, iconColor: const Color(0xFF1565C0),
                          label: 'Est. Wait', value: mlLabel,
                          sub: ml != null ? 'AI prediction' : (mlLoading ? 'Predicting...' : '—'),
                          subColor: ml != null ? const Color(0xFF1565C0) : Colors.grey,
                          isLoading: mlLoading,
                        )),
                      ]),
                      const SizedBox(height: 14),

                      // Status card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Current Status', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
                          const SizedBox(height: 14),
                          _StatusRow(icon: Icons.people_alt_outlined, iconBg: crowdColor.withOpacity(0.1), iconColor: crowdColor, label: 'People in Queue', value: '$count patients', valueColor: crowdColor),
                          _SDivider(),
                          _StatusRow(icon: Icons.bar_chart_rounded, iconBg: crowdColor.withOpacity(0.1), iconColor: crowdColor, label: 'Crowd Level', value: crowdDetail, valueColor: crowdColor),
                          _SDivider(),
                          _StatusRow(
                            icon: Icons.access_time_rounded, iconBg: const Color(0xFFEFF6FF), iconColor: const Color(0xFF1565C0),
                            label: 'Estimated Wait',
                            value: mlLoading ? 'Predicting...' : (ml != null ? '${ml.label}  (${ml.range})' : '—'),
                            valueColor: ml != null ? const Color(0xFF1565C0) : Colors.grey,
                          ),
                          _SDivider(),
                          _ContactRow(phone: phone, onTap: () => _callPhone(phone)),
                        ]),
                      ),
                    ]);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // About
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('About', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
                const SizedBox(height: 10),
                Text('$hospitalName provides 24/7 emergency services with experienced medical staff.',
                    style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280), height: 1.6)),
              ]),
            ),
          ),
          const SizedBox(height: 14),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: _openMaps,
              icon: const Icon(Icons.navigation_rounded, size: 18, color: Color(0xFF045167)),
              label: const Text('Get Directions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFF045167), width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 14)),
            )),
          ),
          const SizedBox(height: 110),
        ]))),

        // Confirm booking
        Container(
          color: Colors.white, padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SizedBox(width: double.infinity, height: 54,
            child: ElevatedButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PreTriageFormScreen(
                hospitalName: hospitalName, hospitalShortName: hospitalShortName, hospitalId: hospitalId))),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF045167),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 3),
              child: const Text('Confirm Booking', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        ),
      ])),
    );
  }

  Widget _logoFallback() => Container(color: const Color(0xFFF3F4F6),
      child: Center(child: Text(hospitalShortName, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Color(0xFF045167)))));
}

class _StatPill extends StatelessWidget {
  final IconData icon; final Color iconColor, subColor; final String label, value, sub; final bool isLoading;
  const _StatPill({required this.icon, required this.iconColor, required this.label, required this.value, required this.sub, required this.subColor, this.isLoading = false});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
    child: Row(children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
        child: isLoading ? Padding(padding: const EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: iconColor)) : Icon(icon, color: iconColor, size: 20)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: iconColor, letterSpacing: -0.5)),
        Text(sub, style: TextStyle(fontSize: 10, color: subColor, fontWeight: FontWeight.w500)),
      ])),
    ]),
  );
}

class _StatusRow extends StatelessWidget {
  final IconData icon; final Color iconBg, iconColor, valueColor; final String label, value;
  const _StatusRow({required this.icon, required this.iconBg, required this.iconColor, required this.label, required this.value, required this.valueColor});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(children: [
      Container(width: 32, height: 32, decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 16, color: iconColor)),
      const SizedBox(width: 12),
      Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: Color(0xFF374151)))),
      Flexible(child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: valueColor), textAlign: TextAlign.end)),
    ]),
  );
}

class _ContactRow extends StatelessWidget {
  final String phone; final VoidCallback onTap;
  const _ContactRow({required this.phone, required this.onTap});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(children: [
      Container(width: 32, height: 32, decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.phone_rounded, size: 16, color: Color(0xFF16A34A))),
      const SizedBox(width: 12),
      const Expanded(child: Text('Contact', style: TextStyle(fontSize: 14, color: Color(0xFF374151)))),
      GestureDetector(onTap: onTap, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: const Color(0xFFE8F5F3), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF045167).withOpacity(0.3))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.call_rounded, size: 13, color: Color(0xFF045167)),
          const SizedBox(width: 5),
          Text(phone.isNotEmpty ? phone : 'N/A', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF045167), decoration: TextDecoration.underline, decorationColor: Color(0xFF045167))),
        ]),
      )),
    ]),
  );
}

class _SDivider extends StatelessWidget {
  @override Widget build(BuildContext context) => Divider(height: 1, color: Colors.grey.shade100);
}