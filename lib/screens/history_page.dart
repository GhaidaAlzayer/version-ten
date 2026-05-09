import 'package:flutter/material.dart';
import 'main_navigation.dart';

class HistoryItem {
  final int id;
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
  });
}

final List<HistoryItem> historyItems = [
  HistoryItem(
    id: 1,
    hospital: 'King Fahd University Hospital',
    hospitalShort: 'KFU',
    date: 'Dec 14, 2024',
    time: '2:30 PM',
    status: 'completed',
    statusColor: Color(0xFF27AE60),
    statusBg: Color(0xFFDCFCE7),
    statusText: 'Completed',
    queueNumber: 7,
    waitTime: '22 mins',
    reason: 'Fever & Headache',
  ),
  HistoryItem(
    id: 2,
    hospital: 'Dr. Sulaiman Al Habib',
    hospitalShort: 'SAH',
    date: 'Dec 10, 2024',
    time: '10:15 AM',
    status: 'completed',
    statusColor: Color(0xFF27AE60),
    statusBg: Color(0xFFDCFCE7),
    statusText: 'Completed',
    queueNumber: 3,
    waitTime: '15 mins',
    reason: 'Regular Checkup',
  ),
  HistoryItem(
    id: 3,
    hospital: 'Almana General Hospital',
    hospitalShort: 'AGH',
    date: 'Dec 5, 2024',
    time: '6:45 PM',
    status: 'cancelled',
    statusColor: Color(0xFFEB5757),
    statusBg: Color(0xFFFEE2E2),
    statusText: 'Cancelled',
    queueNumber: 12,
    waitTime: 'N/A',
    reason: 'Chest Pain',
  ),
  HistoryItem(
    id: 4,
    hospital: 'King Fahd University Hospital',
    hospitalShort: 'KFU',
    date: 'Nov 28, 2024',
    time: '4:20 PM',
    status: 'completed',
    statusColor: Color(0xFF27AE60),
    statusBg: Color(0xFFDCFCE7),
    statusText: 'Completed',
    queueNumber: 5,
    waitTime: '18 mins',
    reason: 'Minor Injury',
  ),
  HistoryItem(
    id: 5,
    hospital: 'Dr. Sulaiman Al Habib',
    hospitalShort: 'SAH',
    date: 'Nov 22, 2024',
    time: '11:30 AM',
    status: 'no-show',
    statusColor: Color(0xFFF2994A),
    statusBg: Color(0xFFFEF3C7),
    statusText: 'No Show',
    queueNumber: 8,
    waitTime: 'N/A',
    reason: 'Abdominal Pain',
  ),
];

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _selectedFilter = 'All';

  List<HistoryItem> get filteredItems {
    if (_selectedFilter == 'All') return historyItems;
    if (_selectedFilter == 'Completed') return historyItems.where((item) => item.status == 'completed').toList();
    if (_selectedFilter == 'Cancelled') return historyItems.where((item) => item.status == 'cancelled' || item.status == 'no-show').toList();
    return historyItems;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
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
                  // Title Row - الباك بوتن دايمًا موجود ويرجع للهوم
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => MainNavigationState.of(context)?.goToTab(0),
                        child: Container(
                          padding: EdgeInsets.all(8),
                          margin: EdgeInsets.only(right: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(50),
                          ),
                          child: Icon(Icons.arrow_back, size: 24, color: Colors.white),
                        ),
                      ),
                      Text(
                        'Queue History',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  // Stats
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text('Total Visits', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
                            SizedBox(height: 4),
                            Text('5', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)),
                          ],
                        ),
                        Column(
                          children: [
                            Text('Completed', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
                            SizedBox(height: 4),
                            Text('3', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFF27AE60))),
                          ],
                        ),
                        Column(
                          children: [
                            Text('Cancelled', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
                            SizedBox(height: 4),
                            Text('2', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFFEB5757))),
                          ],
                        ),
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
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: Offset(0, 2))],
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
            // History List
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 24),
                itemCount: filteredItems.length,
                itemBuilder: (context, index) {
                  final item = filteredItems[index];
                  return Container(
                    margin: EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: Offset(0, 2))],
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          // Hospital Header
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Color(0xFFF3F4F6),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(item.hospitalShort, style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF))),
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.hospital, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
                                    SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.calendar_today, size: 12, color: Color(0xFF6B7280)),
                                        SizedBox(width: 4),
                                        Text('${item.date} • ${item.time}', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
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
                          _buildDetailRow('Wait Time', item.waitTime),
                          SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Status', style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: item.statusBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(item.statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: item.statusColor)),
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
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text('View Details', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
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
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? Colors.white : Color(0xFF6B7280),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
      ],
    );
  }
}