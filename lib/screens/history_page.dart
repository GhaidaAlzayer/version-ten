import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'main_navigation.dart';

class HistoryItem {
  final String id;
  final String hospital;
  final String hospitalShort;
  final String date;
  final String time;
  final String status;
  final Color statusColor;
  final Color statusBg;
  final String statusText;
  final int queueNumber;
  final String waitTime;
  final String reason;
  final String ticketNumber;

  HistoryItem({
    required this.id,
    required this.hospital,
    required this.hospitalShort,
    required this.date,
    required this.time,
    required this.status,
    required this.statusColor,
    required this.statusBg,
    required this.statusText,
    required this.queueNumber,
    required this.waitTime,
    required this.reason,
    required this.ticketNumber,
  });

  factory HistoryItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
    final date = createdAt != null
        ? '${_monthName(createdAt.month)} ${createdAt.day}, ${createdAt.year}'
        : 'N/A';
    final time = createdAt != null ? _formatTime(createdAt) : 'N/A';

    final status = data['status'] ?? 'unknown';
    Color statusColor;
    Color statusBg;
    String statusText;

    switch (status) {
      case 'completed':
        statusColor = Color(0xFF27AE60);
        statusBg = Color(0xFFDCFCE7);
        statusText = 'Completed';
        break;
      case 'cancelled':
        statusColor = Color(0xFFEB5757);
        statusBg = Color(0xFFFEE2E2);
        statusText = 'Cancelled';
        break;
      default:
        statusColor = Color(0xFFF2994A);
        statusBg = Color(0xFFFEF3C7);
        statusText = 'No Show';
    }

    final waitMins = data['estimatedWaitMins'];
    final waitTime = (status == 'completed' && waitMins != null)
        ? '$waitMins mins'
        : 'N/A';

    final symptoms = data['symptoms'] ?? '';
    final severity = data['severity'] ?? '';
    final reason = symptoms.toString().isNotEmpty
        ? symptoms
        : severity.toString().isNotEmpty
            ? severity
            : 'N/A';

    return HistoryItem(
      id: doc.id,
      hospital: data['hospitalName'] ?? 'Unknown Hospital',
      hospitalShort: data['hospitalShortName'] ?? '??',
      date: date,
      time: time,
      status: status,
      statusColor: statusColor,
      statusBg: statusBg,
      statusText: statusText,
      queueNumber: data['queuePosition'] ?? 0,
      waitTime: waitTime,
      reason: reason,
      ticketNumber: data['ticketNumber'] ?? '',
    );
  }

  static String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  static String _formatTime(DateTime dt) {
    final hour = dt.hour > 12
        ? dt.hour - 12
        : dt.hour == 0
            ? 12
            : dt.hour;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _selectedFilter = 'All';

  Stream<List<HistoryItem>> _historyStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) return Stream.value([]);

    return FirebaseFirestore.instance
        .collection('queue')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs
          .map((doc) => HistoryItem.fromFirestore(doc))
          .toList();
      items.sort((a, b) => b.date.compareTo(a.date));
      return items;
    });
  }

  List<HistoryItem> _applyFilter(List<HistoryItem> items) {
    if (_selectedFilter == 'Completed') {
      return items.where((i) => i.status == 'completed').toList();
    } else if (_selectedFilter == 'Cancelled') {
      return items
          .where((i) => i.status == 'cancelled' || i.status == 'no-show')
          .toList();
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F5F5),
      body: SafeArea(
        child: StreamBuilder<List<HistoryItem>>(
          stream: _historyStream(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text('Error: ${snapshot.error}',
                    style: TextStyle(color: Colors.red)),
              );
            }

            final allItems = snapshot.data ?? [];
            final filteredItems = _applyFilter(allItems);

            final totalVisits = allItems.length;
            final completedCount =
                allItems.where((i) => i.status == 'completed').length;
            final cancelledCount =
                allItems.where((i) => i.status != 'completed').length;

            return Column(
              children: [
                // Header
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF045167), Color(0xFF056782)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () =>
                                MainNavigationState.of(context)?.goToTab(0),
                            child: Container(
                              padding: EdgeInsets.all(8),
                              margin: EdgeInsets.only(right: 16),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(50),
                              ),
                              child: Icon(Icons.arrow_back,
                                  size: 24, color: Colors.white),
                            ),
                          ),
                          Text('Queue History',
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white)),
                        ],
                      ),
                      SizedBox(height: 16),
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStat('Total Visits', '$totalVisits',
                                Colors.white),
                            _buildStat('Completed', '$completedCount',
                                Color(0xFF27AE60)),
                            _buildStat('Cancelled', '$cancelledCount',
                                Color(0xFFEB5757)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Filter Tabs
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 8,
                            offset: Offset(0, 2))
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _buildFilterTab('All')),
                        Expanded(child: _buildFilterTab('Completed')),
                        Expanded(child: _buildFilterTab('Cancelled')),
                      ],
                    ),
                  ),
                ),

                // List
                Expanded(
                  child: snapshot.connectionState == ConnectionState.waiting
                      ? Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF045167)))
                      : filteredItems.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.history,
                                      size: 64, color: Color(0xFFD1D5DB)),
                                  SizedBox(height: 16),
                                  Text('No history found',
                                      style: TextStyle(
                                          color: Color(0xFF6B7280),
                                          fontSize: 16)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              itemCount: filteredItems.length,
                              itemBuilder: (context, index) {
                                return _buildHistoryCard(filteredItems[index]);
                              },
                            ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 12, color: Colors.white.withOpacity(0.8))),
        SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: valueColor)),
      ],
    );
  }

  Widget _buildHistoryCard(HistoryItem item) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 8,
              offset: Offset(0, 2))
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                      color: Color(0xFFF3F4F6), shape: BoxShape.circle),
                  child: Center(
                    child: Text(item.hospitalShort,
                        style: TextStyle(
                            fontSize: 14, color: Color(0xFF9CA3AF))),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.hospital,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF045167))),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 12, color: Color(0xFF6B7280)),
                          SizedBox(width: 4),
                          Text('${item.date} • ${item.time}',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF6B7280))),
                        ],
                      ),
                    ],
                  ),
                ),
                if (item.status == 'completed')
                  Icon(Icons.check_circle, size: 24, color: Color(0xFF27AE60))
                else if (item.status == 'cancelled')
                  Icon(Icons.cancel, size: 24, color: Color(0xFFEB5757))
                else
                  Icon(Icons.warning, size: 24, color: Color(0xFFF2994A)),
              ],
            ),
            Divider(height: 32, color: Color(0xFFE5E7EB)),
            _buildDetailRow('Reason for Visit', item.reason),
            SizedBox(height: 12),
            _buildDetailRow('Queue Number', '#${item.queueNumber}'),
            SizedBox(height: 12),
            _buildDetailRow('Ticket', item.ticketNumber),
            SizedBox(height: 12),
            _buildDetailRow('Wait Time', item.waitTime),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Status',
                    style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: item.statusBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(item.statusText,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: item.statusColor)),
                ),
              ],
            ),
            if (item.status == 'completed')
              Container(
                margin: EdgeInsets.only(top: 16),
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF0A96A0).withOpacity(0.1),
                    foregroundColor: Color(0xFF0A96A0),
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('View Details',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label) {
    final bool isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Color(0xFF045167) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                fontSize: 14,
                fontWeight:
                    isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? Colors.white : Color(0xFF6B7280),
              )),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        Text(value,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF045167))),
      ],
    );
  }
}