import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../constants/colors.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  CollectionReference get _notifRef {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications');
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _iconColor(String type) {
    switch (type) {
      case 'queue':       return AppColors.triageOrange;
      case 'appointment': return AppColors.primaryTeal;
      default:            return AppColors.textGray;
    }
  }

  IconData _icon(String type) {
    switch (type) {
      case 'queue':       return Icons.hourglass_empty;
      case 'appointment': return Icons.calendar_today;
      default:            return Icons.info_outline;
    }
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)   return '${diff.inHours}h ago';
    if (diff.inDays < 7)     return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(time);
  }

  Future<void> _markAsRead(String docId) async {
    await _notifRef.doc(docId).update({'read': true});
  }

  Future<void> _markAllRead() async {
    final batch = FirebaseFirestore.instance.batch();
    final unread = await _notifRef.where('read', isEqualTo: false).get();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Notifications',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: const Text(
              'Mark all read',
              style: TextStyle(color: AppColors.primaryTeal),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppColors.primaryTeal,
          unselectedLabelColor: AppColors.textGray,
          indicatorColor: AppColors.primaryTeal,
          onTap: (_) => setState(() {}),
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Queue'),
            Tab(text: 'Appointments'),
            Tab(text: 'System'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _NotifList(
            notifRef: _notifRef,
            typeFilter: null,
            iconColor: _iconColor,
            icon: _icon,
            timeAgo: _timeAgo,
            onRead: _markAsRead,
          ),
          _NotifList(
            notifRef: _notifRef,
            typeFilter: 'queue',
            iconColor: _iconColor,
            icon: _icon,
            timeAgo: _timeAgo,
            onRead: _markAsRead,
          ),
          _NotifList(
            notifRef: _notifRef,
            typeFilter: 'appointment',
            iconColor: _iconColor,
            icon: _icon,
            timeAgo: _timeAgo,
            onRead: _markAsRead,
          ),
          _NotifList(
            notifRef: _notifRef,
            typeFilter: 'system',
            iconColor: _iconColor,
            icon: _icon,
            timeAgo: _timeAgo,
            onRead: _markAsRead,
          ),
        ],
      ),
    );
  }
}

// ── Widget منفصل لكل تاب ──────────────────────────────────────────────────────
class _NotifList extends StatelessWidget {
  final CollectionReference notifRef;
  final String? typeFilter;
  final Color Function(String) iconColor;
  final IconData Function(String) icon;
  final String Function(DateTime) timeAgo;
  final Future<void> Function(String) onRead;

  const _NotifList({
    required this.notifRef,
    required this.typeFilter,
    required this.iconColor,
    required this.icon,
    required this.timeAgo,
    required this.onRead,
  });

  @override
  Widget build(BuildContext context) {
    Query query = notifRef.orderBy('time', descending: true);
    if (typeFilter != null) {
      query = query.where('type', isEqualTo: typeFilter);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        // ── Loading ──────────────────────────────────────────────────────────
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primaryTeal),
          );
        }

        // ── Error ────────────────────────────────────────────────────────────
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 48,
                    color: AppColors.textGray.withOpacity(0.5)),
                const SizedBox(height: 12),
                const Text('Something went wrong',
                    style: TextStyle(fontSize: 15, color: AppColors.textGray)),
              ],
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        // ── Empty ────────────────────────────────────────────────────────────
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_none, size: 64,
                    color: AppColors.textGray.withOpacity(0.5)),
                const SizedBox(height: 16),
                const Text('No notifications',
                    style: TextStyle(fontSize: 16, color: AppColors.textGray)),
              ],
            ),
          );
        }

        // ── List ─────────────────────────────────────────────────────────────
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final doc  = docs[i];
            final data = doc.data() as Map<String, dynamic>;
            final read = data['read'] as bool? ?? false;
            final type = data['type'] as String? ?? 'system';
            final time = (data['time'] as Timestamp?)?.toDate() ?? DateTime.now();

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onRead(doc.id),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: read
                        ? Colors.white
                        : AppColors.primaryTeal.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── نقطة زرقاء للإشعارات غير المقروءة ────────────────
                      if (!read)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 6, right: 12),
                          decoration: const BoxDecoration(
                            color: AppColors.info,
                            shape: BoxShape.circle,
                          ),
                        ),

                      // ── أيقونة نوع الإشعار ────────────────────────────────
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: iconColor(type).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon(type),
                            color: iconColor(type), size: 22),
                      ),
                      const SizedBox(width: 16),

                      // ── محتوى الإشعار ──────────────────────────────────────
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data['title'] as String? ?? '',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: read
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              data['message'] as String? ?? '',
                              style: const TextStyle(
                                  fontSize: 14, color: AppColors.textGray),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              timeAgo(time),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textGray.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}