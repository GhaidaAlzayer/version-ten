// lib/screens/ticket_screen.dart
// Fixes:
//  1. Back button → My Tickets (tab 1)
//  2. Beautiful iOS-style timeline
//  3. Live wait time — re-calls ML when queue changes, sends notification if time changes significantly

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'main_navigation.dart';
import '../services/notification_service.dart';
import '../services/ml_wait_service.dart';

class TicketScreen extends StatelessWidget {
  final String ticketId, ticketNumber, hospitalName, hospitalShortName, patientName, nationalId;
  final String hospitalImageUrl;

  const TicketScreen({
    super.key,
    required this.ticketId,
    required this.ticketNumber,
    required this.hospitalName,
    required this.hospitalShortName,
    required this.patientName,
    required this.nationalId,
    this.hospitalImageUrl = '',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F5F8),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('queue').doc(ticketId).snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFF045167)));
            final data     = snap.data!.data() as Map<String, dynamic>? ?? {};
            final status   = data['status']    as String? ?? 'waiting';
            final severity = data['severity']  as String? ?? 'stable';
            final hospId   = data['hospitalId'] as String? ?? '';

            if (status == 'cancelled') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 1)), (r) => false);
              });
            }

            return StreamBuilder<QuerySnapshot>(
              stream: hospId.isEmpty ? const Stream.empty()
                  : FirebaseFirestore.instance.collection('queue')
                      .where('hospitalId', isEqualTo: hospId)
                      .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
                      .orderBy('createdAt').snapshots(),
              builder: (context, queueSnap) {
                final queueDocs    = queueSnap.data?.docs ?? [];
                final idx          = queueDocs.indexWhere((d) => d.id == ticketId);
                final livePosition = idx >= 0 ? idx + 1 : (data['queuePosition'] as int? ?? 0);
                final totalQueue   = queueDocs.length;

                int avgPain = 5;
                if (queueDocs.isNotEmpty) {
                  int total = 0;
                  for (final doc in queueDocs) {
                    final d = doc.data() as Map<String, dynamic>;
                    final pain = d['painLevel'];
                    int score = 5;
                    if (pain is int)    score = pain.clamp(1, 10);
                    if (pain is double) score = pain.toInt().clamp(1, 10);
                    total += score;
                  }
                  avgPain = (total / queueDocs.length).round().clamp(1, 10);
                }

                return Column(children: [
                  _Header(status: status, ticketId: ticketId, ticketNumber: ticketNumber),
                  Expanded(child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                    child: Column(children: [
                      _LiveTicketCard(
                        ticketId: ticketId, hospId: hospId,
                        ticketNumber: ticketNumber, hospitalName: hospitalName,
                        hospitalShortName: hospitalShortName, patientName: patientName,
                        status: status, severity: severity,
                        position: livePosition, totalQueue: totalQueue,
                        avgPainScore: avgPain, data: data,
                        hospitalImageUrl: hospitalImageUrl,
                      ),
                      const SizedBox(height: 16),
                      _QrCard(ticketId: ticketId, ticketNumber: ticketNumber, nationalId: nationalId, status: status),
                      const SizedBox(height: 16),
                      _EmergencyCard(hospitalId: hospId),
                      const SizedBox(height: 16),
                      _InstructionCard(status: status),
                      const SizedBox(height: 16),
                      if (status == 'waiting' || status == 'arrived')
                        _CancelButton(ticketId: ticketId, ticketNumber: ticketNumber, hospitalId: hospId),
                    ]),
                  )),
                ]);
              },
            );
          },
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final String status, ticketId, ticketNumber;
  const _Header({required this.status, required this.ticketId, required this.ticketNumber});
  @override Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    child: Row(children: [
      GestureDetector(
        // ── FIXED: back → My Tickets tab (tab 1) ──────────────────────────
        onTap: () => Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 1)), (r) => false),
        child: Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(50)),
            child: const Icon(Icons.arrow_back, size: 22, color: Color(0xFF045167))),
      ),
      const SizedBox(width: 14),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('My Active Ticket', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
        Text('Live updates enabled', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
      ])),
      _LivePulse(status: status),
    ]),
  );
}

// ── Live ticket card with ML prediction ───────────────────────────────────────
class _LiveTicketCard extends StatefulWidget {
  final String ticketId, hospId, ticketNumber, hospitalName, hospitalShortName, patientName, status, severity, hospitalImageUrl;
  final int position, totalQueue, avgPainScore;
  final Map<String, dynamic> data;

  const _LiveTicketCard({
    required this.ticketId, required this.hospId, required this.ticketNumber,
    required this.hospitalName, required this.hospitalShortName, required this.patientName,
    required this.status, required this.severity, required this.position,
    required this.totalQueue, required this.avgPainScore, required this.data,
    this.hospitalImageUrl = '',
  });

  @override State<_LiveTicketCard> createState() => _LiveTicketCardState();
}

class _LiveTicketCardState extends State<_LiveTicketCard> {
  int? _lastNotifiedWait; // track last notified value to avoid spam

  Color get _gradStart => switch (widget.severity) { 'critical' => const Color(0xFF7F1D1D), 'moderate' => const Color(0xFF78350F), _ => const Color(0xFF033D4E) };
  Color get _gradEnd   => switch (widget.severity) { 'critical' => const Color(0xFFDC2626), 'moderate' => const Color(0xFFF59E0B), _ => const Color(0xFF0891B2) };

  String _ordinal(int n) => n == 1 ? '1st' : n == 2 ? '2nd' : n == 3 ? '3rd' : '${n}th';
  String _fmtTs(dynamic ts) { try { return DateFormat('HH:mm').format((ts as Timestamp).toDate()); } catch (_) { return '—'; } }

  // Send notification if wait time changed by more than 3 mins
  Future<void> _notifyIfChanged(int newWait) async {
    if (_lastNotifiedWait == null) { _lastNotifiedWait = newWait; return; }
    final diff = (newWait - _lastNotifiedWait!).abs();
    if (diff >= 3) {
      final increased = newWait > _lastNotifiedWait!;
      _lastNotifiedWait = newWait;
      await NotificationService.addNotification(
        type:    'wait_update',
        title:   increased ? '⏱ Wait Time Increased' : '🎉 Wait Time Decreased',
        message: increased
            ? 'A priority case joined ahead of you. Your new estimated wait is ~$newWait mins (you are #${widget.position} in queue).'
            : 'Good news! Someone left the queue. Your new estimated wait is ~$newWait mins (you are #${widget.position} in queue).',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final actualWait = widget.data['actualWaitMins'] as int?;

    return FutureBuilder<MlWaitResult?>(
      key: ValueKey('ml_${widget.hospId}_${widget.totalQueue}_${widget.avgPainScore}'),
      future: (widget.status == 'waiting' || widget.status == 'arrived')
          ? MlWaitService.predict(hospitalId: widget.hospId, queueLength: widget.totalQueue, painScore: widget.avgPainScore)
          : Future.value(null),
      builder: (context, mlSnap) {
        final ml          = mlSnap.data;
        final mlLoading   = mlSnap.connectionState == ConnectionState.waiting;
        final displayWait = ml?.estimatedWaitMins ?? (widget.data['mlEstimatedWaitMins'] as int?) ?? (widget.position > 0 ? widget.position * 10 : 0);
        final mlRange     = ml?.range ?? (widget.data['mlWaitRange'] as String? ?? '');

        // Trigger notification check when ML result arrives
        if (ml != null && !mlLoading) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _notifyIfChanged(ml.estimatedWaitMins));
        }

        return Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 6))]),
          child: Column(children: [
            // Gradient header
            Container(
              width: double.infinity, padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [_gradStart, _gradEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(children: [
                Container(width: 70, height: 70,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withOpacity(0.5), width: 2.5),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 16, offset: const Offset(0, 6))]),
                  child: ClipOval(child: widget.hospitalImageUrl.isNotEmpty
                      ? Padding(padding: const EdgeInsets.all(10), child: CachedNetworkImage(imageUrl: widget.hospitalImageUrl, fit: BoxFit.contain, errorWidget: (_, __, ___) => _Logo(text: widget.hospitalShortName)))
                      : _Logo(text: widget.hospitalShortName)),
                ),
                const SizedBox(height: 10),
                Text(widget.hospitalName, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Container(height: 1, color: Colors.white.withOpacity(0.2)),
                const SizedBox(height: 14),
                const Text('TICKET NUMBER', style: TextStyle(color: Colors.white60, fontSize: 11, letterSpacing: 1.5)),
                const SizedBox(height: 4),
                Text('#${widget.ticketNumber}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 2)),
              ]),
            ),

            Padding(padding: const EdgeInsets.all(20), child: Column(children: [

              // ── Status badge ───────────────────────────────────────────
              _StatusBadge(status: widget.status),
              const SizedBox(height: 22),

              // ── iOS-style timeline ─────────────────────────────────────
              _IosTimeline(
                bookedAt:    widget.data['createdAt'],
                arrivedAt:   widget.data['arrivedAt'],
                startedAt:   widget.data['startedAt'],
                completedAt: widget.data['completedAt'],
                fmtTs:       _fmtTs,
              ),
              const SizedBox(height: 22),

              // ── Wait time box ──────────────────────────────────────────
              Container(
                width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [const Color(0xFF0369A1).withOpacity(0.06), const Color(0xFF0891B2).withOpacity(0.04)]),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF0369A1).withOpacity(0.15)),
                ),
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (mlLoading)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0369A1)))
                    else
                      const Icon(Icons.access_time_rounded, size: 18, color: Color(0xFF0369A1)),
                    const SizedBox(width: 8),
                    if (widget.status == 'completed')
                      Text(actualWait != null ? 'Actual Wait: $actualWait mins' : 'Visit complete',
                          style: const TextStyle(fontSize: 16, color: Color(0xFF16A34A), fontWeight: FontWeight.w600))
                    else if (mlLoading)
                      const Text('Updating wait time...', style: TextStyle(fontSize: 15, color: Color(0xFF0369A1)))
                    else ...[
                      const Text('Est. Wait', style: TextStyle(fontSize: 15, color: Color(0xFF6B7280))),
                      const SizedBox(width: 10),
                      Text('$displayWait', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Color(0xFF045167), letterSpacing: -1)),
                      const Padding(padding: EdgeInsets.only(top: 14, left: 2), child: Text('min', style: TextStyle(fontSize: 14, color: Color(0xFF6B7280)))),
                    ],
                  ]),
                  if (mlRange.isNotEmpty && widget.status != 'completed') ...[
                    const SizedBox(height: 6),
                    Text('Range: $mlRange  •  AI prediction', style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
                  ],
                  if (widget.status != 'completed' && !mlLoading) ...[
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFF16A34A), shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      const Text('Updates live as queue changes', style: TextStyle(fontSize: 10, color: Color(0xFF9CA3AF))),
                    ]),
                  ],
                ]),
              ),
              const SizedBox(height: 14),

              // Position badge
              if (widget.position > 0 && widget.status != 'completed' && widget.status != 'cancelled')
                _PositionBadge(position: widget.position, ordinal: _ordinal(widget.position)),
              const SizedBox(height: 12),

              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.person_outline_rounded, size: 15, color: Color(0xFF9CA3AF)),
                const SizedBox(width: 5),
                Text(widget.patientName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF374151))),
              ]),
            ])),
          ]),
        );
      },
    );
  }
}

// ── Status badge ──────────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override Widget build(BuildContext context) {
    final cfg = switch (status) {
      'arrived'     => (color: const Color(0xFF1D4ED8), bg: const Color(0xFFEFF6FF), icon: Icons.where_to_vote_rounded,    label: 'Arrived — Waiting to be called'),
      'in_progress' => (color: const Color(0xFFB45309), bg: const Color(0xFFFFFBEB), icon: Icons.medical_services_rounded,  label: 'In Progress — Being seen now'),
      'completed'   => (color: const Color(0xFF15803D), bg: const Color(0xFFF0FDF4), icon: Icons.check_circle_rounded,      label: 'Visit Completed'),
      _             => (color: const Color(0xFF374151), bg: const Color(0xFFF9FAFB), icon: Icons.hourglass_top_rounded,     label: 'Waiting in Queue'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(color: cfg.bg, borderRadius: BorderRadius.circular(50), border: Border.all(color: cfg.color.withOpacity(0.2))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(cfg.icon, size: 16, color: cfg.color),
        const SizedBox(width: 8),
        Text(cfg.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cfg.color)),
      ]),
    );
  }
}

// ── Beautiful iOS-style timeline ──────────────────────────────────────────────
class _IosTimeline extends StatelessWidget {
  final dynamic bookedAt, arrivedAt, startedAt, completedAt;
  final String Function(dynamic) fmtTs;
  const _IosTimeline({required this.bookedAt, required this.arrivedAt, required this.startedAt, required this.completedAt, required this.fmtTs});

  @override Widget build(BuildContext context) {
    final steps = [
      (label: 'Booked',   ts: bookedAt,    color: const Color(0xFF0891B2), icon: Icons.bookmark_added_rounded),
      (label: 'Arrived',  ts: arrivedAt,   color: const Color(0xFF7C3AED), icon: Icons.location_on_rounded),
      (label: 'In Care',  ts: startedAt,   color: const Color(0xFFF59E0B), icon: Icons.favorite_rounded),
      (label: 'Done',     ts: completedAt, color: const Color(0xFF16A34A), icon: Icons.check_rounded),
    ];

    return Column(children: [
      // Circles + connector row
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final leftDone  = steps[i ~/ 2].ts != null;
          final rightDone = steps[(i ~/ 2) + 1].ts != null;
          return Expanded(child: Container(
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: leftDone && rightDone
                  ? LinearGradient(colors: [steps[i ~/ 2].color, steps[(i ~/ 2) + 1].color])
                  : null,
              color: leftDone && !rightDone ? steps[i ~/ 2].color.withOpacity(0.25) : (!leftDone ? const Color(0xFFE5E7EB) : null),
            ),
          ));
        }
        final step = steps[i ~/ 2];
        final done = step.ts != null;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          width: 48, height: 48,
          decoration: BoxDecoration(
            color: done ? step.color : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: done ? step.color : const Color(0xFFE2E8F0), width: done ? 0 : 2),
            boxShadow: done ? [
              BoxShadow(color: step.color.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4)),
              BoxShadow(color: step.color.withOpacity(0.15), blurRadius: 24, offset: const Offset(0, 8)),
            ] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)],
          ),
          child: Icon(done ? step.icon : step.icon, color: done ? Colors.white : const Color(0xFFD1D5DB), size: 22),
        );
      })),
      const SizedBox(height: 10),
      // Labels row
      Row(children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) return const Expanded(child: SizedBox());
        final step = steps[i ~/ 2]; final done = step.ts != null; final time = fmtTs(step.ts);
        return SizedBox(width: 48, child: Column(children: [
          Text(step.label, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                  color: done ? step.color : const Color(0xFFD1D5DB))),
          if (done && time != '—')
            Text(time, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w500)),
        ]));
      })),
    ]);
  }
}

// ── Position badge ────────────────────────────────────────────────────────────
class _PositionBadge extends StatefulWidget {
  final int position; final String ordinal;
  const _PositionBadge({required this.position, required this.ordinal});
  @override State<_PositionBadge> createState() => _PositionBadgeState();
}
class _PositionBadgeState extends State<_PositionBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  late final Animation<double> _pulse  = Tween<double>(begin: 0.88, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    builder: (_, child) => Transform.scale(scale: _pulse.value, child: child),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(50),
        border: Border.all(color: const Color(0xFFBFDBFE), width: 1.5),
        boxShadow: [BoxShadow(color: const Color(0xFF1D4ED8).withOpacity(0.1), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.people_alt_rounded, size: 16, color: Color(0xFF1D4ED8)),
        const SizedBox(width: 8),
        Text('You are  ', style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: FadeTransition(opacity: anim, child: child)),
          child: Text(widget.ordinal, key: ValueKey(widget.position), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1D4ED8))),
        ),
        const Text('  in line', style: TextStyle(fontSize: 13, color: Color(0xFF1D4ED8))),
        const SizedBox(width: 8),
        _Dot(),
      ]),
    ),
  );
}
class _Dot extends StatefulWidget { @override State<_Dot> createState() => _DotState(); }
class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => FadeTransition(opacity: Tween<double>(begin: 0.2, end: 1.0).animate(_c),
      child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF1D4ED8), shape: BoxShape.circle)));
}

// ── Live pulse dot ────────────────────────────────────────────────────────────
class _LivePulse extends StatefulWidget {
  final String status;
  const _LivePulse({required this.status});
  @override State<_LivePulse> createState() => _LivePulseState();
}
class _LivePulseState extends State<_LivePulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override void dispose() { _c.dispose(); super.dispose(); }
  Color get _color => switch (widget.status) { 'arrived' => const Color(0xFF1565C0), 'in_progress' => const Color(0xFFF59E0B), 'completed' => const Color(0xFF16A34A), _ => const Color(0xFF0891B2) };
  @override Widget build(BuildContext context) {
    if (widget.status == 'completed') return const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 22);
    return FadeTransition(opacity: Tween<double>(begin: 0.3, end: 1.0).animate(_c), child: Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: _color, shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: _color.withOpacity(0.4), blurRadius: 6)])),
      const SizedBox(width: 5),
      Text('LIVE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _color, letterSpacing: 1)),
    ]));
  }
}

// ── QR card ───────────────────────────────────────────────────────────────────
class _QrCard extends StatelessWidget {
  final String ticketId, ticketNumber, nationalId, status;
  const _QrCard({required this.ticketId, required this.ticketNumber, required this.nationalId, required this.status});
  bool get _scanned => status == 'arrived' || status == 'in_progress' || status == 'completed';
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))]),
    child: Column(children: [
      Text(_scanned ? '✓  QR Scanned — Checked In' : 'Show at hospital reception',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _scanned ? const Color(0xFF16A34A) : const Color(0xFF6B7280))),
      const SizedBox(height: 16),
      Stack(alignment: Alignment.center, children: [
        Opacity(opacity: _scanned ? 0.2 : 1.0,
            child: Container(padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE5E7EB))),
                child: QrImageView(data: 'QLIFE|$ticketId|$ticketNumber|$nationalId', version: QrVersions.auto, size: 170, backgroundColor: Colors.white))),
        if (_scanned) Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFF16A34A), borderRadius: BorderRadius.circular(12)),
            child: const Text('CHECKED IN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1.5))),
      ]),
      const SizedBox(height: 14),
      Text('#$ticketNumber', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF045167), letterSpacing: 1.2)),
      const SizedBox(height: 3),
      Text('ID: $nationalId', style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
    ]),
  );
}

// ── Emergency contact ─────────────────────────────────────────────────────────
class _EmergencyCard extends StatelessWidget {
  final String hospitalId;
  const _EmergencyCard({required this.hospitalId});
  @override Widget build(BuildContext context) {
    if (hospitalId.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('hospitals').doc(hospitalId).get(),
      builder: (_, snap) {
        final phone = snap.hasData && snap.data!.exists ? ((snap.data!.data() as Map)['phone']?.toString() ?? 'N/A') : '...';
        return Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)]),
          child: Row(children: [
            Container(width: 42, height: 42, decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                child: const Icon(Icons.phone_rounded, color: Color(0xFF16A34A), size: 20)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Emergency Contact', style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              Text(phone, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFF045167))),
            ])),
            GestureDetector(onTap: () async { final uri = Uri(scheme: 'tel', path: phone); if (await canLaunchUrl(uri)) await launchUrl(uri); },
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF16A34A), borderRadius: BorderRadius.circular(20)),
                    child: const Text('Call', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)))),
          ]),
        );
      },
    );
  }
}

// ── Instructions ──────────────────────────────────────────────────────────────
class _InstructionCard extends StatelessWidget {
  final String status;
  const _InstructionCard({required this.status});
  @override Widget build(BuildContext context) => switch (status) {
    'completed'   => _banner(const Color(0xFFF0FDF4), const Color(0xFF86EFAC), Icons.check_circle_rounded, const Color(0xFF15803D), 'Your visit is complete and saved to your history.', null),
    'in_progress' => _banner(const Color(0xFFFFFBEB), null, Icons.bolt_rounded, const Color(0xFFB45309), 'You are being seen now. Stay with the medical staff.', const Color(0xFFF59E0B)),
    'arrived'     => _banner(const Color(0xFFEFF6FF), null, Icons.where_to_vote_rounded, const Color(0xFF1D4ED8), "Checked in! Please take a seat — staff will call you shortly.", const Color(0xFF3B82F6)),
    _             => Container(padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: Color(0xFFF97316), width: 4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Before You Arrive', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFEA580C))),
          const SizedBox(height: 8),
          ...['Arrive before your estimated time to keep your spot', 'Bring your National ID or Iqama', 'Enable notifications to get real-time updates']
              .map((t) => Padding(padding: const EdgeInsets.only(bottom: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  ', style: TextStyle(color: Color(0xFFF97316), fontWeight: FontWeight.bold)),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 13, color: Color(0xFF92400E), height: 1.4))),
              ]))),
        ])),
  };
  Widget _banner(Color bg, Color? border, IconData icon, Color clr, String msg, Color? left) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14),
        border: left != null ? Border(left: BorderSide(color: left, width: 4)) : (border != null ? Border.all(color: border) : null)),
    child: Row(children: [Icon(icon, color: clr, size: 22), const SizedBox(width: 12), Expanded(child: Text(msg, style: TextStyle(fontSize: 13, color: clr, height: 1.4)))]),
  );
}

// ── Cancel button ─────────────────────────────────────────────────────────────
class _CancelButton extends StatelessWidget {
  final String ticketId, ticketNumber, hospitalId;
  const _CancelButton({required this.ticketId, required this.ticketNumber, required this.hospitalId});

  static Future<void> _renumber(String hId) async {
    if (hId.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('queue')
          .where('hospitalId', isEqualTo: hId).where('status', whereIn: ['waiting', 'arrived', 'in_progress']).orderBy('createdAt').get();
      final batch = FirebaseFirestore.instance.batch();
      for (int i = 0; i < snap.docs.length; i++) batch.update(snap.docs[i].reference, {'queuePosition': i + 1});
      await batch.commit();
    } catch (_) {}
  }

  @override Widget build(BuildContext context) => SizedBox(width: double.infinity, height: 50,
    child: OutlinedButton(
      onPressed: () => _confirm(context),
      style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      child: const Text('Cancel Booking', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFFEF4444))),
    ),
  );

  void _confirm(BuildContext ctx) => showDialog(context: ctx, builder: (_) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    title: const Text('Cancel Booking?', style: TextStyle(fontWeight: FontWeight.w700)),
    content: Text('Are you sure you want to cancel ticket #$ticketNumber?'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep It', style: TextStyle(color: Color(0xFF045167)))),
      ElevatedButton(
        onPressed: () async {
          Navigator.pop(ctx);
          await FirebaseFirestore.instance.collection('queue').doc(ticketId).update({'status': 'cancelled', 'cancelledAt': FieldValue.serverTimestamp()});
          await NotificationService.addNotification(type: 'system', title: 'Booking Cancelled ❌', message: 'Your ticket #$ticketNumber has been cancelled.');
          await _renumber(hospitalId);
          MlWaitService.recalculate(hospitalId: hospitalId, triggeredBy: 'cancel');
          if (ctx.mounted) Navigator.of(ctx).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 1)), (r) => false);
        },
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        child: const Text('Yes, Cancel', style: TextStyle(color: Colors.white)),
      ),
    ],
  ));
}

class _Logo extends StatelessWidget {
  final String text;
  const _Logo({required this.text});
  @override Widget build(BuildContext context) => Container(color: const Color(0xFFF3F4F6),
      child: Center(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF045167)))));
}