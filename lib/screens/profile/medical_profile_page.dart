import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../constants/colors.dart';
import '../../data/mock_data.dart';
import 'medical_profile_form.dart';

class MedicalProfilePage extends StatelessWidget {
  const MedicalProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = mockUserProfile;
    final height = (user['height'] as num?)?.toDouble() ?? 0;
    final weight = (user['weight'] as num?)?.toDouble() ?? 0;
    final bmi = height > 0 && weight > 0 ? weight / ((height / 100) * (height / 100)) : 0.0;
    String bmiCategory = '—';
    Color bmiColor = AppColors.textGray;
    if (bmi > 0) {
      if (bmi < 18.5) {
        bmiCategory = 'Underweight';
        bmiColor = AppColors.warning;
      } else if (bmi < 25) {
        bmiCategory = 'Normal';
        bmiColor = AppColors.success;
      } else if (bmi < 30) {
        bmiCategory = 'Overweight';
        bmiColor = AppColors.triageOrange;
      } else {
        bmiCategory = 'Obese';
        bmiColor = AppColors.triageRed;
      }
    }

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
          'Medical Profile',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: AppColors.primaryTeal),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MedicalProfileFormScreen()),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionCard(
              title: 'Basic Information',
              child: Column(
                children: [
                  Text(
                    user['bloodType'] as String? ?? '—',
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryTeal,
                    ),
                  ),
                  const Text('Blood Type', style: TextStyle(fontSize: 14, color: AppColors.textGray)),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text(
                            '${user['height'] ?? '—'}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                          ),
                          const Text('Height (cm)', style: TextStyle(fontSize: 12, color: AppColors.textGray)),
                        ],
                      ),
                      Column(
                        children: [
                          Text(
                            '${user['weight'] ?? '—'}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                          ),
                          const Text('Weight (kg)', style: TextStyle(fontSize: 12, color: AppColors.textGray)),
                        ],
                      ),
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: bmiColor.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              bmi > 0 ? bmi.toStringAsFixed(1) : '—',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: bmiColor),
                            ),
                          ),
                          Text(bmiCategory, style: TextStyle(fontSize: 12, color: bmiColor)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Allergies',
              child: (user['allergies'] as List?)?.isNotEmpty == true
                  ? Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (user['allergies'] as List)
                          .map((a) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(a as String, style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
                              ))
                          .toList(),
                    )
                  : const Text('No allergies recorded', style: TextStyle(color: AppColors.textGray)),
              action: const Text('Add', style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Chronic Diseases',
              child: (user['chronicDiseases'] as List?)?.isNotEmpty == true
                  ? Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (user['chronicDiseases'] as List)
                          .map((c) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.triageOrange.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(c as String, style: const TextStyle(color: AppColors.triageOrange, fontWeight: FontWeight.w600)),
                              ))
                          .toList(),
                    )
                  : const Text('No chronic diseases', style: TextStyle(color: AppColors.textGray)),
              action: const Text('Add', style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Current Medications',
              child: (user['medications'] as List?)?.isNotEmpty == true
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: (user['medications'] as List)
                          .map((m) {
                            final map = m as Map;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${map['name']} ${map['dosage']} - ${map['frequency']}',
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          })
                          .toList(),
                    )
                  : const Text('No current medications', style: TextStyle(color: AppColors.textGray)),
              action: const Text('Add', style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Vaccination History',
              child: (user['vaccinations'] as List?)?.isNotEmpty == true
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: (user['vaccinations'] as List)
                          .map((v) {
                            final map = v as Map;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${map['name']} - ${DateFormat('MMM y').format(map['date'] as DateTime)}',
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          })
                          .toList(),
                    )
                  : const Text('No vaccinations recorded', style: TextStyle(color: AppColors.textGray)),
              action: const Text('Add', style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Emergency Contact',
              child: user['emergencyContact'] != null
                  ? Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (user['emergencyContact'] as Map)['name'] as String? ?? '—',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                (user['emergencyContact'] as Map)['phone'] as String? ?? '—',
                                style: const TextStyle(fontSize: 14, color: AppColors.textGray),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.phone, color: AppColors.success),
                          onPressed: () {},
                        ),
                      ],
                    )
                  : const Text('No emergency contact', style: TextStyle(color: AppColors.textGray)),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MedicalProfileFormScreen()),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryTeal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text('Edit Profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? action;

  const _SectionCard({required this.title, required this.child, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              if (action != null) action!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
