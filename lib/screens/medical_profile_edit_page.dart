import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_colors.dart';

class MedicalProfileEditPage extends StatefulWidget {
  const MedicalProfileEditPage({super.key});

  @override
  State<MedicalProfileEditPage> createState() => _MedicalProfileEditPageState();
}

class _MedicalProfileEditPageState extends State<MedicalProfileEditPage> {
  String _selectedBloodType = '';
  final _allergies = <String>[];
  final _chronicDiseases = <String>[];
  final _allergyController = TextEditingController();
  final _medicationsController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  // ── NEW: Other chronic disease text field ──
  final _otherDiseaseController = TextEditingController();
  bool _otherDiseaseSelected = false;

  bool _isLoading = false;
  bool _isFetching = true;

  static const _knownDiseases = ['Diabetes', 'Hypertension', 'Asthma', 'Heart Disease'];

  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  Future<void> _loadExistingData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('medical')
          .doc('profile')
          .get();
      if (mounted && doc.exists) {
        final data = doc.data()!;
        final saved = List<String>.from(data['chronicDiseases'] ?? []);
        setState(() {
          _selectedBloodType = data['bloodType'] ?? '';
          _allergies.addAll(List<String>.from(data['allergies'] ?? []));
          // Split known vs "other" diseases
          for (final d in saved) {
            if (_knownDiseases.contains(d)) {
              _chronicDiseases.add(d);
            } else {
              // Anything not in known list goes to "Other" field
              _otherDiseaseSelected = true;
              _otherDiseaseController.text = d;
            }
          }
          _medicationsController.text = data['medications'] ?? '';
          _emergencyNameController.text = data['emergencyName'] ?? '';
          _emergencyPhoneController.text = data['emergencyPhone'] ?? '';
        });
      }
    }
    if (mounted) setState(() => _isFetching = false);
  }

  Future<void> _saveData() async {
    if (_selectedBloodType.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a blood type')),
      );
      return;
    }

    setState(() => _isLoading = true);

    // Build final list: known diseases + other if filled
    final allDiseases = [..._chronicDiseases];
    if (_otherDiseaseSelected && _otherDiseaseController.text.trim().isNotEmpty) {
      allDiseases.add(_otherDiseaseController.text.trim());
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('medical')
          .doc('profile')
          .set({
        'bloodType': _selectedBloodType,
        'allergies': _allergies,
        'chronicDiseases': allDiseases,
        'medications': _medicationsController.text.trim(),
        'emergencyName': _emergencyNameController.text.trim(),
        'emergencyPhone': _emergencyPhoneController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    if (mounted) {
      setState(() => _isLoading = false);
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Medical profile saved successfully'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  void dispose() {
    _allergyController.dispose();
    _medicationsController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _otherDiseaseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.primaryTeal),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Edit Medical Profile',
          style: TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w600),
        ),
      ),
      body: _isFetching
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Medical Information Section
                  const Text('Medical Information',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Blood Type
                        Row(children: [
                          Icon(Icons.water_drop, size: 18, color: Colors.red[400]),
                          const SizedBox(width: 8),
                          const Text('Blood Type *', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: _selectedBloodType.isEmpty ? null : _selectedBloodType,
                          hint: const Text('Select blood type'),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.gray50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                          items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                              .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                              .toList(),
                          onChanged: (val) => setState(() => _selectedBloodType = val ?? ''),
                        ),
                        const SizedBox(height: 20),

                        // Chronic Conditions
                        Row(children: [
                          Icon(Icons.favorite_border, size: 18, color: Colors.orange[400]),
                          const SizedBox(width: 8),
                          const Text('Chronic Conditions', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.gray50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              // Known diseases
                              ..._knownDiseases.map((disease) {
                                return CheckboxListTile(
                                  title: Text(disease, style: const TextStyle(fontSize: 14)),
                                  value: _chronicDiseases.contains(disease),
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        _chronicDiseases.add(disease);
                                      } else {
                                        _chronicDiseases.remove(disease);
                                      }
                                    });
                                  },
                                  activeColor: AppColors.primaryTeal,
                                  dense: true,
                                );
                              }),

                              // ── Other option ──────────────────────────────
                              CheckboxListTile(
                                title: const Text('Other', style: TextStyle(fontSize: 14)),
                                value: _otherDiseaseSelected,
                                onChanged: (val) {
                                  setState(() {
                                    _otherDiseaseSelected = val ?? false;
                                    if (!_otherDiseaseSelected) {
                                      _otherDiseaseController.clear();
                                    }
                                  });
                                },
                                activeColor: AppColors.primaryTeal,
                                dense: true,
                              ),

                              // Text field appears only when Other is checked
                              if (_otherDiseaseSelected)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: TextField(
                                    controller: _otherDiseaseController,
                                    autofocus: true,
                                    decoration: InputDecoration(
                                      hintText: 'Describe your condition',
                                      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGray),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: AppColors.primaryTeal.withOpacity(0.4)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: AppColors.primaryTeal.withOpacity(0.3)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(color: AppColors.primaryTeal),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Allergies
                        Row(children: [
                          Icon(Icons.error_outline, size: 18, color: Colors.red[400]),
                          const SizedBox(width: 8),
                          const Text('Allergies', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _allergyController,
                                decoration: InputDecoration(
                                  hintText: 'Enter any allergies (e.g., Penicillin, Peanuts)',
                                  hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGray),
                                  filled: true,
                                  fillColor: AppColors.gray50,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () {
                                if (_allergyController.text.isNotEmpty) {
                                  setState(() {
                                    _allergies.add(_allergyController.text.trim());
                                    _allergyController.clear();
                                  });
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryTeal,
                                padding: const EdgeInsets.all(16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Icon(Icons.add, color: Colors.white),
                            ),
                          ],
                        ),
                        if (_allergies.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _allergies.map((a) => Chip(
                              label: Text(a),
                              deleteIcon: const Icon(Icons.close, size: 16),
                              onDeleted: () => setState(() => _allergies.remove(a)),
                              backgroundColor: AppColors.triageRed.withOpacity(0.1),
                              labelStyle: const TextStyle(color: AppColors.triageRed),
                            )).toList(),
                          ),
                        ],
                        const SizedBox(height: 20),

                        // Current Medications
                        Row(children: [
                          Icon(Icons.medication_outlined, size: 18, color: Colors.green[600]),
                          const SizedBox(width: 8),
                          const Text('Current Medications', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _medicationsController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Enter any current medications',
                            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGray),
                            filled: true,
                            fillColor: AppColors.gray50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Emergency Contact Section
                  const Text('Emergency Contact',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primaryTeal)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.person_outline, size: 18, color: AppColors.textGray),
                          const SizedBox(width: 8),
                          const Text('Contact Name', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _emergencyNameController,
                          decoration: InputDecoration(
                            hintText: 'Enter emergency contact name',
                            hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGray),
                            filled: true,
                            fillColor: AppColors.gray50,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(children: [
                          const Icon(Icons.phone_outlined, size: 18, color: AppColors.textGray),
                          const SizedBox(width: 8),
                          const Text('Contact Phone', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                              decoration: BoxDecoration(
                                color: AppColors.gray50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text('+966', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _emergencyPhoneController,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  hintText: '50 987 6543',
                                  hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGray),
                                  filled: true,
                                  fillColor: AppColors.gray50,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _saveData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryTeal,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Save Medical Information',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}