import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_colors.dart';
import '../widgets/status_bar.dart';
import 'medical_profile_edit_page.dart';

class MedicalProfilePage extends StatefulWidget {
  const MedicalProfilePage({super.key});

  @override
  State<MedicalProfilePage> createState() => _MedicalProfilePageState();
}

class _MedicalProfilePageState extends State<MedicalProfilePage> {
  bool _hasData = false;
  bool _isLoading = true;
  String _fullName = '';
  String _uid = '';
  Map<String, dynamic> _medicalData = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _uid = user.uid;

      // جيب اسم المستخدم
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      // جيب البيانات الطبية
      final medicalDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('medical')
          .doc('profile')
          .get();

      if (mounted) {
        setState(() {
          _fullName = userDoc.data()?['fullName'] ?? '';
          if (medicalDoc.exists && medicalDoc.data() != null) {
            _medicalData = medicalDoc.data()!;
            _hasData = true;
          }
          _isLoading = false;
        });
      }
    }
  }

  void _openEdit() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const MedicalProfileEditPage()),
    );
    if (result == true && mounted) {
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.primaryTeal, AppColors.primaryTealHover],
                ),
              ),
              child: Column(
                children: [
                  // AppBar
                  SizedBox(
                    height: 56,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                        const Text(
                          'Medical Profile',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // User info
                  Padding(
                    padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.person, size: 28, color: Colors.white),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fullName.isEmpty ? '...' : _fullName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'ID: QLife-${_uid.substring(0, 8).toUpperCase()}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _hasData
                      ? _buildFullView()
                      : _buildEmptyState(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.gray100,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.description_outlined, size: 48, color: AppColors.primaryTeal.withOpacity(0.6)),
            ),
            const SizedBox(height: 24),
            const Text(
              'No Medical Information Added',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primaryTeal),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'You haven\'t added your medical information yet. Add your details to help medical staff provide better care.',
              style: TextStyle(fontSize: 14, color: AppColors.textGray),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _openEdit,
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text(
                  'Add Medical Information',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryTeal,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullView() {
    final allergies = List<String>.from(_medicalData['allergies'] ?? []);
    final chronicDiseases = List<String>.from(_medicalData['chronicDiseases'] ?? []);
    final medications = _medicalData['medications'] ?? '';
    final emergencyName = _medicalData['emergencyName'] ?? '';
    final emergencyPhone = _medicalData['emergencyPhone'] ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Medical Information Card
          const Text('Medical Information',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(Icons.water_drop, Colors.red, 'Blood Type', _medicalData['bloodType'] ?? '-'),
                const Divider(height: 24),
                _infoRow(Icons.favorite_border, Colors.orange, 'Chronic Conditions',
                    chronicDiseases.isEmpty ? 'None' : chronicDiseases.join(', ')),
                const Divider(height: 24),
                _infoRow(Icons.error_outline, Colors.red, 'Allergies',
                    allergies.isEmpty ? 'None' : allergies.join(', ')),
                const Divider(height: 24),
                _infoRow(Icons.medication_outlined, Colors.green, 'Medications',
                    medications.isEmpty ? 'None' : medications),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Emergency Contact Card
          const Text('Emergency Contact',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(Icons.person_outline, AppColors.primaryTeal, 'Contact Name',
                    emergencyName.isEmpty ? 'Not set' : emergencyName),
                const Divider(height: 24),
                _infoRow(Icons.phone_outlined, AppColors.primaryTeal, 'Phone',
                    emergencyPhone.isEmpty ? 'Not set' : '+966 $emergencyPhone'),
              ],
            ),
          ),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _openEdit,
              icon: const Icon(Icons.edit, size: 20, color: AppColors.primaryTeal),
              label: const Text('Edit Medical Profile',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primaryTeal),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, Color iconColor, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textGray)),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark)),
            ],
          ),
        ),
      ],
    );
  }
}