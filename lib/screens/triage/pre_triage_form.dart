import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/colors.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class PreTriageFormScreen extends StatefulWidget {
  const PreTriageFormScreen({super.key});

  @override
  State<PreTriageFormScreen> createState() => _PreTriageFormScreenState();
}

class _PreTriageFormScreenState extends State<PreTriageFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _complaintController = TextEditingController();
  final _medicationsController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _symptoms = <String>{};
  double _painLevel = 5.0;
  String? _duration;
  final _medicalHistory = <String>{};
  int _currentStep = 0;
  static const _symptomOptions = [
    'Fever',
    'Cough',
    'Chest Pain',
    'Shortness of Breath',
    'Dizziness',
    'Nausea',
    'Injury',
    'Other',
  ];
  static const _durationOptions = [
    'Less than 1 hour',
    '1-6 hours',
    '6-24 hours',
    'More than 24 hours',
  ];
  static const _historyOptions = ['Diabetes', 'Hypertension', 'Heart Disease', 'Asthma'];

  @override
  void dispose() {
    _complaintController.dispose();
    _medicationsController.dispose();
    _allergiesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Assessment Submitted'),
          content: const Text('Your medical assessment has been submitted. You will receive your queue ticket shortly.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryTeal),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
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
          'Medical Assessment',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: (_currentStep + 1) / 7,
            backgroundColor: AppColors.borderGray,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryTeal),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('1. Chief Complaint'),
                    const SizedBox(height: 8),
                    CustomTextField(
                      controller: _complaintController,
                      label: 'Describe your main concern',
                      hint: 'What brought you in today?',
                      prefixIcon: Icons.notes,
                      maxLines: 3,
                      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('2. Symptoms'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _symptomOptions.map((s) {
                        final selected = _symptoms.contains(s);
                        return FilterChip(
                          label: Text(s),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            if (selected) {
                              _symptoms.remove(s);
                            } else {
                              _symptoms.add(s);
                            }
                          }),
                          selectedColor: AppColors.primaryTeal.withOpacity(0.2),
                          checkmarkColor: AppColors.primaryTeal,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('3. Pain Level (1-10)'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('😢', style: TextStyle(fontSize: 24)),
                        Expanded(
                          child: Slider(
                            value: _painLevel,
                            min: 1,
                            max: 10,
                            divisions: 9,
                            activeColor: AppColors.primaryTeal,
                            onChanged: (v) => setState(() => _painLevel = v),
                          ),
                        ),
                        Text('😫', style: TextStyle(fontSize: 24)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('4. Duration'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _duration,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: AppColors.borderGray)),
                      ),
                      hint: const Text('Select duration'),
                      items: _durationOptions.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                      onChanged: (v) => setState(() => _duration = v),
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('5. Medical History'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _historyOptions.map((h) {
                        final selected = _medicalHistory.contains(h);
                        return FilterChip(
                          label: Text(h),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            if (selected) {
                              _medicalHistory.remove(h);
                            } else {
                              _medicalHistory.add(h);
                            }
                          }),
                          selectedColor: AppColors.primaryTeal.withOpacity(0.2),
                          checkmarkColor: AppColors.primaryTeal,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('6. Current Medications'),
                    const SizedBox(height: 8),
                    CustomTextField(
                      controller: _medicationsController,
                      label: 'List current medications',
                      hint: 'e.g. Aspirin 100mg daily',
                      prefixIcon: Icons.medication,
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('7. Allergies'),
                    const SizedBox(height: 8),
                    CustomTextField(
                      controller: _allergiesController,
                      label: 'Known allergies',
                      hint: 'e.g. Penicillin, nuts',
                      prefixIcon: Icons.warning_amber,
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: CustomButton(
                            text: 'Back',
                            onPressed: () => Navigator.pop(context),
                            outlined: true,
                            backgroundColor: Colors.transparent,
                            textColor: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: CustomButton(
                            text: 'Submit',
                            onPressed: _submit,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.textDark,
      ),
    );
  }
}
