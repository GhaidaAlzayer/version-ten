import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../constants/app_colors.dart';
import '../services/notification_service.dart';
import 'ticket_screen.dart';
import 'select_hospital_screen.dart';

class MyTicketsPage extends StatefulWidget {
  const MyTicketsPage({super.key});
  @override
  State<MyTicketsPage> createState() => _MyTicketsPageState();
}

class _MyTicketsPageState extends State<MyTicketsPage> {
  int _tabIndex = 0;

  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Column(children: [
          Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 4, offset: const Offset(0, 1))],
            ),
            child: const Text('My Tickets',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w600,
                    color: AppColors.primaryTeal)),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                  color: AppColors.gray100,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                _tab('Active', 0),
                _tab('Past', 1),
              ]),
            ),
          ),

          Expanded(
            child: _tabIndex == 0
                ? _ActiveTab(userId: _userId)
                : _PastTab(userId: _userId),
          ),
        ]),
      ),
    );
  }

  Widget _tab(String label, int index) {
    final active = _tabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: active
                ? [BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 3, offset: const Offset(0, 1))]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(label,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? AppColors.primaryTeal : AppColors.textGray)),
        ),
      ),
    );
  }
}

// ── Active tab ────────────────────────────────────────────────────────────────
class _ActiveTab extends StatelessWidget {
  final String userId;
  const _ActiveTab({required this.userId});

  @override
  Widget build(BuildContext context) {
    if (userId.isEmpty) return _emptyState(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('queue')
          .where('userId', isEqualTo: userId)
          .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF045167)));
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return _emptyState(context);

        final sorted = List.from(docs)
          ..sort((a, b) {
            final aT = (a.data() as Map)['createdAt'];
            final bT = (b.data() as Map)['createdAt'];
            if (aT == null || bT == null) return 0;
            return bT.compareTo(aT);
          });

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: sorted.length,
          itemBuilder: (_, i) {
            final doc  = sorted[i];
            final data = doc.data() as Map<String, dynamic>;
            return _ActiveTicketCard(docId: doc.id, data: data);
          },
        );
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.confirmation_number_outlined,
            size: 64, color: AppColors.borderGray),
        const SizedBox(height: 16),
        const Text('No Active Tickets',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w600,
                color: AppColors.textGray)),
        const SizedBox(height: 8),
        Text('Book an appointment to get started',
            style: TextStyle(fontSize: 14, color: AppColors.gray400)),
        const SizedBox(height: 28),
        ElevatedButton(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SelectHospitalScreen())),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryTeal,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Book New Ticket',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      ]),
    );
  }
}

// ── Single active ticket card ─────────────────────────────────────────────────
class _ActiveTicketCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _ActiveTicketCard({required this.docId, required this.data});

  Color _statusColor(String s) {
    switch (s) {
      case 'arrived':     return const Color(0xFF1565C0);
      case 'in_progress': return const Color(0xFFF59E0B);
      default:            return const Color(0xFF6B7280);
    }
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'arrived':     return 'Arrived';
      case 'in_progress': return 'In Progress';
      default:            return 'Waiting';
    }
  }

  // ── إعادة ترقيم القائمة بعد الإلغاء ─────────────────────────────────────
  static Future<void> _renumberQueue(String hId) async {
    if (hId.isEmpty) return;
    try {
      final db   = FirebaseFirestore.instance;
      final snap = await db
          .collection('queue')
          .where('hospitalId', isEqualTo: hId)
          .where('status', whereIn: ['waiting', 'arrived', 'in_progress'])
          .orderBy('createdAt')
          .get();
      final batch = db.batch();
      for (int i = 0; i < snap.docs.length; i++) {
        batch.update(snap.docs[i].reference, {
          'queuePosition':     i + 1,
          'estimatedWaitMins': (i + 1) * 15,
        });
      }
      await batch.commit();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final status       = data['status']           as String? ?? 'waiting';
    final ticketNumber = data['ticketNumber']      as String? ?? '';
    final hospitalName = data['hospitalName']      as String? ?? '';
    final shortName    = data['hospitalShortName'] as String? ?? '';
    final hospitalId   = data['hospitalId']        as String? ?? '';
    final patientName  = data['patientName']       as String? ?? '';
    final nationalId   = data['nationalId']        as String? ?? '';
    final position     = data['queuePosition']     as int?    ?? 0;
    final waitMins     = data['estimatedWaitMins'] as int?    ?? 0;
    const total        = 20;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        // Top coloured strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF045167), Color(0xFF0A96A0)],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('#$ticketNumber',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800,
                      color: Colors.white, letterSpacing: 1)),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_statusLabel(status),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),

        // Body
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Row(children: [
              const Icon(Icons.local_hospital_outlined,
                  size: 16, color: Color(0xFF6B7280)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(hospitalName,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600,
                        color: Color(0xFF045167))),
              ),
            ]),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                child: _InfoChip(
                  icon: Icons.people_outline_rounded,
                  label: 'Position',
                  value: '$position of $total',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoChip(
                  icon: Icons.access_time_rounded,
                  label: 'Est. Wait',
                  value: '$waitMins min',
                ),
              ),
            ]),
            const SizedBox(height: 12),

            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: position > 0 && total > 0 ? position / total : 0,
                minHeight: 6,
                backgroundColor: const Color(0xFFE5E7EB),
                valueColor: AlwaysStoppedAnimation<Color>(
                    _statusColor(status)),
              ),
            ),
            const SizedBox(height: 16),

            Row(children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TicketScreen(
                        ticketId:          docId,
                        ticketNumber:      ticketNumber,
                        hospitalName:      hospitalName,
                        hospitalShortName: shortName,
                        patientName:       patientName,
                        nationalId:        nationalId,
                      ),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF045167),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('View Ticket',
                      style: TextStyle(
                          color: Colors.white, fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _confirmCancel(
                    context,
                    ticketNumber: ticketNumber,
                    hospitalId:   hospitalId,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFEF4444)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Cancel',
                      style: TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }

  void _confirmCancel(
    BuildContext ctx, {
    required String ticketNumber,
    required String hospitalId,
  }) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Booking?',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep It'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);

              // ── تحديث الحالة ──────────────────────────────────────
              await FirebaseFirestore.instance
                  .collection('queue')
                  .doc(docId)
                  .update({
                'status':      'cancelled',
                'cancelledAt': FieldValue.serverTimestamp(),
              });

              // ── إشعار الإلغاء ← التغيير الجديد ──────────────────
              await NotificationService.addNotification(
                type:    'system',
                title:   'Booking Cancelled ❌',
                message: 'Your ticket #$ticketNumber has been cancelled successfully.',
              );

              // ── إعادة ترقيم القائمة ───────────────────────────────
              await _renumberQueue(hospitalId);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444)),
            child: const Text('Yes, Cancel',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

// ── Small info chip ───────────────────────────────────────────────────────────
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoChip(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Icon(icon, size: 14, color: const Color(0xFF6B7280)),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 10, color: Color(0xFF9CA3AF))),
            Text(value,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700,
                    color: Color(0xFF045167))),
          ],
        ),
      ]),
    );
  }
}

// ── Past tab ──────────────────────────────────────────────────────────────────
class _PastTab extends StatelessWidget {
  final String userId;
  const _PastTab({required this.userId});

  @override
  Widget build(BuildContext context) {
    if (userId.isEmpty) {
      return const Center(
          child: Text('Sign in to see history',
              style: TextStyle(color: AppColors.textGray)));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('queue')
          .where('userId', isEqualTo: userId)
          .where('status', whereIn: ['completed', 'cancelled'])
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF045167)));
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Text('No past tickets yet',
                style: TextStyle(fontSize: 15, color: AppColors.textGray)),
          );
        }

        final sorted = List.from(docs)
          ..sort((a, b) {
            final aT = (a.data() as Map)['createdAt'];
            final bT = (b.data() as Map)['createdAt'];
            if (aT == null || bT == null) return 0;
            return bT.compareTo(aT);
          });

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: sorted.length,
          itemBuilder: (_, i) {
            final data = sorted[i].data() as Map<String, dynamic>;
            return _PastTicketCard(data: data);
          },
        );
      },
    );
  }
}

// ── Past ticket card ──────────────────────────────────────────────────────────
class _PastTicketCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _PastTicketCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final status       = data['status']           as String? ?? '';
    final ticketNumber = data['ticketNumber']      as String? ?? '';
    final hospitalName = data['hospitalName']      as String? ?? '';
    final shortName    = data['hospitalShortName'] as String? ?? '';
    final patientName  = data['patientName']       as String? ?? '';
    final symptoms     = data['symptoms']          as String? ?? '';
    final severity     = data['severity']          as String? ?? 'stable';
    final waitMins     = data['estimatedWaitMins'] as int?    ?? 0;

    final isCompleted  = status == 'completed';
    final statusColor  = isCompleted
        ? const Color(0xFF16A34A)
        : const Color(0xFFEF4444);
    final statusBg     = isCompleted
        ? const Color(0xFFDCFCE7)
        : const Color(0xFFFEE2E2);
    final statusLabel  = isCompleted ? 'Completed' : 'Cancelled';

    String formatTs(dynamic ts) {
      if (ts == null) return '';
      try {
        final dt = (ts as dynamic).toDate() as DateTime;
        return '${dt.day}/${dt.month}/${dt.year}';
      } catch (_) { return ''; }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(children: [
        Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF045167).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(shortName,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700,
                      color: Color(0xFF045167))),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hospitalName,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600,
                        color: Color(0xFF045167))),
                const SizedBox(height: 2),
                Text(formatTs(data['createdAt']),
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(statusLabel,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700,
                    color: statusColor)),
          ),
        ]),
        const Divider(height: 24, color: Color(0xFFE5E7EB)),
        _row('Ticket', '#$ticketNumber'),
        const SizedBox(height: 8),
        _row('Patient', patientName),
        const SizedBox(height: 8),
        _row('Reason', symptoms.isEmpty ? '—' : symptoms),
        const SizedBox(height: 8),
        _row('Severity',
            severity[0].toUpperCase() + severity.substring(1)),
        if (isCompleted) ...[
          const SizedBox(height: 8),
          _row('Wait Time', '$waitMins min'),
        ],
      ]),
    );
  }

  Widget _row(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
      Flexible(
        child: Text(value,
            textAlign: TextAlign.right,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600,
                color: Color(0xFF045167))),
      ),
    ],
  );
}