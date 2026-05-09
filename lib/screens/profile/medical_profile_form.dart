import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/colors.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class MedicalProfileFormScreen extends StatefulWidget {
  const MedicalProfileFormScreen({super.key});

  @override
  State<MedicalProfileFormScreen> createState() => _MedicalProfileFormScreenState();
}

class _MedicalProfileFormScreenState extends State<MedicalProfileFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _heightController = TextEditingController(text: '175');
  final _weightController = TextEditingController(text: '78');
  final _allergiesController = TextEditingController();
  final _medicationNameController = TextEditingController();
  final _medicationDosageController = TextEditingController();
  final _medicationFreqController = TextEditingController();
  final _contactNameController = TextEditingController(text: 'Sara Al-Rashid');
  final _contactRelationController = TextEditingController(text: 'Spouse');
  final _contactPhoneController = TextEditingController(text: '+966 50 987 6543');
  String? _bloodType;
  final _chronicDiseases = <String>{};
  final _medications = <Map<String, String>>[];
  static const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-'];
  static const _chronicOptions = ['Diabetes', 'Hypertension', 'Asthma', 'Heart Disease', 'Other'];

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    _allergiesController.dispose();
    _medicationNameController.dispose();
    _medicationDosageController.dispose();
    _medicationFreqController.dispose();
    _contactNameController.dispose();
    _contactRelationController.dispose();
    _contactPhoneController.dispose();
    super.dispose();
  }

  void _addMedication() {
    if (_medicationNameController.text.isNotEmpty) {
      setState(() {
        _medications.add({
          'name': _medicationNameController.text,
          'dosage': _medicationDosageController.text,
          'frequency': _medicationFreqController.text,
        });
        _medicationNameController.clear();
        _medicationDosageController.clear();
        _medicationFreqController.clear();
      });
    }
  }

  void _save() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(context);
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
          'Edit Medical Profile',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Blood Type',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _bloodType,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: AppColors.borderGray)),
                ),
                items: _bloodTypes.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                onChanged: (v) => setState(() => _bloodType = v),
              ),
              const SizedBox(height: 24),
              CustomTextField(
                controller: _heightController,
                label: 'Height (cm)',
                hint: 'e.g. 175',
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _weightController,
                label: 'Weight (kg)',
                hint: 'e.g. 78',
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 24),
              Text(
                'Allergies',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              CustomTextField(
                controller: _allergiesController,
                hint: 'Add allergies (comma separated)',
                label: 'Allergies',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Penicillin', 'Aspirin', 'Peanuts', 'Latex', 'Shellfish'].map((a) {
                  return ActionChip(
                    label: Text(a),
                    onPressed: () => _allergiesController.text += '${_allergiesController.text.isNotEmpty ? ", " : ""}$a',
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              Text(
                'Chronic Diseases',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _chronicOptions.map((c) {
                  final selected = _chronicDiseases.contains(c);
                  return FilterChip(
                    label: Text(c),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      if (selected) _chronicDiseases.remove(c);
                      else _chronicDiseases.add(c);
                    }),
                    selectedColor: AppColors.primaryTeal.withOpacity(0.2),
                    checkmarkColor: AppColors.primaryTeal,
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              Text(
                'Current Medications',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ..._medications.map((m) => ListTile(
                    title: Text('${m['name']} ${m['dosage']} - ${m['frequency']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: AppColors.error),
                      onPressed: () => setState(() => _medications.remove(m)),
                    ),
                  )),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _medicationNameController,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _medicationDosageController,
                      decoration: const InputDecoration(
                        labelText: 'Dosage',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _medicationFreqController,
                      decoration: const InputDecoration(
                        labelText: 'Freq',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: AppColors.primaryTeal),
                    onPressed: _addMedication,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Emergency Contact',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _contactNameController,
                label: 'Name',
                hint: 'Contact name',
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _contactRelationController,
                label: 'Relationship',
                hint: 'e.g. Spouse',
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _contactPhoneController,
                label: 'Phone',
                hint: 'Phone number',
                keyboardType: TextInputType.phone,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      text: 'Cancel',
                      onPressed: () => Navigator.pop(context),
                      outlined: true,
                      backgroundColor: Colors.transparent,
                      textColor: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: CustomButton(
                      text: 'Save Profile',
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
