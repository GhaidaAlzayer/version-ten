// lib/screens/pre_triage_form_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'ticket_screen.dart';
import '../services/notification_service.dart';
import '../services/ml_wait_service.dart';

class PreTriageFormScreen extends StatefulWidget {
  final String hospitalName;
  final String hospitalShortName;
  final String hospitalId;

  const PreTriageFormScreen({
    super.key,
    required this.hospitalName,
    required this.hospitalShortName,
    required this.hospitalId,
  });

  @override
  State<PreTriageFormScreen> createState() => _PreTriageFormScreenState();
}

class _PreTriageFormScreenState extends State<PreTriageFormScreen> {
  // ── Patient type ──────────────────────────────────────────────────────────
  bool _bookingForSelf = true;

  // Self info (from Firestore)
  String _selfName = '';
  String _selfId   = '';
  bool   _selfLoading = true;

  // Other patient fields
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl  = TextEditingController();
  final _otherIdCtrl   = TextEditingController();

  // Shared
  final _symptomsCtrl = TextEditingController();
  double? _painLevel;
  bool? _canWalk;
  bool? _difficultyBreathing;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSelf();
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _otherIdCtrl.dispose();
    _symptomsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSelf() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) { setState(() => _selfLoading = false); return; }
      final doc  = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data() ?? {};
      if (mounted) setState(() {
        _selfName    = data['fullName']?.toString()   ?? '';
        _selfId      = data['nationalId']?.toString() ?? '';
        _selfLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _selfLoading = false);
    }
  }

  // ── Computed values ───────────────────────────────────────────────────────
  String get _finalName => _bookingForSelf
      ? _selfName
      : '${_firstNameCtrl.text.trim()} ${_lastNameCtrl.text.trim()}'.trim();

  String get _finalId => _bookingForSelf ? _selfId : _otherIdCtrl.text.trim();

  int get _painScore {
    if (_painLevel != null) return _painLevel!.toInt();
    if (_difficultyBreathing == true && _canWalk == false) return 10;
    if (_difficultyBreathing == true) return 9;
    if (_canWalk == false) return 6;
    return 5;
  }

  String get _severity {
    if (_difficultyBreathing == true) return 'critical';
    final p = _painLevel ?? 5.0;
    if (p >= 8) return 'critical';
    if (_canWalk == false || p >= 5) return 'moderate';
    return 'stable';
  }

  bool get _isCritical => _severity == 'critical';

  String _genTicket() {
    final p = widget.hospitalShortName.replaceAll(' ', '').toUpperCase()
        .substring(0, widget.hospitalShortName.length.clamp(0, 3));
    return '$p-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
  }

  // ── Submit ────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    setState(() => _error = null);

    // Validate other-patient fields
    if (!_bookingForSelf) {
      if (_firstNameCtrl.text.trim().isEmpty || _lastNameCtrl.text.trim().isEmpty) {
        setState(() => _error = 'Please enter the patient\'s first and last name');
        return;
      }
      if (_otherIdCtrl.text.trim().length != 10) {
        setState(() => _error = 'National ID must be 10 digits');
        return;
      }
    } else {
      if (_selfId.length != 10) {
        setState(() => _error = 'Your account has no valid National ID.\nPlease update your profile first.');
        return;
      }
    }

    if (_canWalk == null || _difficultyBreathing == null) {
      setState(() => _error = 'Please answer both mobility and breathing questions');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user      = FirebaseAuth.instance.currentUser;
      final ticket    = _genTicket();

      // Get FCM token safely (never crashes)
      String fcmToken = '';
      try { fcmToken = await FirebaseMessaging.instance.getToken() ?? ''; } catch (_) {}

      // Count queue
      final existing = await FirebaseFirestore.instance
          .collection('queue')
          .where('hospitalId', isEqualTo: widget.hospitalId)
          .where('status', whereIn: ['waiting', 'arrived'])
          .get();
      final position = existing.docs.length + 1;

      // ML prediction (safe — never crashes)
      MlWaitResult? ml;
      try {
        ml = await MlWaitService.predict(
          hospitalId:  widget.hospitalId,
          queueLength: position,
          painScore:   _painScore,
        );
      } catch (_) {}
      final waitMins = ml?.estimatedWaitMins ?? (position * 10);

      // Write to Firestore
      final docRef = await FirebaseFirestore.instance.collection('queue').add({
        'patientName':         _finalName,
        'nationalId':          _finalId,
        'ticketNumber':        ticket,
        'hospitalId':          widget.hospitalId,
        'hospitalName':        widget.hospitalName,
        'hospitalShortName':   widget.hospitalShortName,
        'userId':              user?.uid ?? '',
        'bookedForSelf':       _bookingForSelf,
        'fcmToken':            fcmToken,
        'symptoms':            _symptomsCtrl.text.trim(),
        'painLevel':           _painScore,
        'canWalk':             _canWalk,
        'difficultyBreathing': _difficultyBreathing,
        'severity':            _severity,
        'status':              'waiting',
        'queuePosition':       position,
        'estimatedWaitMins':   waitMins,
        'mlEstimatedWaitMins': waitMins,
        'mlCrowdLevel':        ml?.crowdLevel,
        'mlWaitRange':         ml?.range,
        'mlLastUpdatedAt':     FieldValue.serverTimestamp(),
        'arrivalTime':         FieldValue.serverTimestamp(),
        'createdAt':           FieldValue.serverTimestamp(),
        'completedAt':         null,
        'cancelledAt':         null,
      });

      // Notification (safe)
      try {
        await NotificationService.addNotification(
          type:    'appointment',
          title:   'Booking Confirmed ✅',
          message: 'Ticket #$ticket at ${widget.hospitalName}. '
                   'Est. wait: ~$waitMins mins. You are #$position in queue.',
        );
      } catch (_) {}

      // Recalculate others (fire and forget)
      MlWaitService.recalculate(hospitalId: widget.hospitalId, triggeredBy: 'new_booking');

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => TicketScreen(
          ticketId:          docRef.id,
          ticketNumber:      ticket,
          hospitalName:      widget.hospitalName,
          hospitalShortName: widget.hospitalShortName,
          patientName:       _finalName,
          nationalId:        _finalId,
        )),
        (route) => false,
      );
    } catch (e) {
      if (mounted) setState(() {
        _error     = 'Booking failed: ${e.toString().split(']').last.trim()}';
        _isLoading = false;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(child: Column(children: [

        // ── Header ──────────────────────────────────────────────────────────
        Container(color: Colors.white, padding: const EdgeInsets.all(20),
          child: Column(children: [
            Row(children: [
              GestureDetector(onTap: () => Navigator.pop(context),
                child: Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(50)),
                    child: const Icon(Icons.arrow_back, size: 24, color: Color(0xFF045167)))),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                Text('Triage Assessment', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
                SizedBox(height: 2),
                Text('* Required fields', style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
              ])),
            ]),
            const SizedBox(height: 14),
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Container(width: 36, height: 36, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: Center(child: Text(widget.hospitalShortName, style: const TextStyle(fontSize: 10, color: Color(0xFF045167), fontWeight: FontWeight.w700)))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Selected Hospital', style: TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
                  Text(widget.hospitalName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
                ])),
              ]),
            ),
          ]),
        ),

        // ── Form ────────────────────────────────────────────────────────────
        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [

            // Warning
            _warnBanner(),
            const SizedBox(height: 16),

            // Critical alert
            if (_isCritical) ...[_criticalAlert(), const SizedBox(height: 16)],

            // ── Patient info card ──────────────────────────────────────────
            _Card(title: 'Patient Information *', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

              // Toggle row
              Row(children: [
                Expanded(child: _TypeBtn(
                  label: 'Myself', icon: Icons.person_rounded,
                  selected: _bookingForSelf,
                  onTap: () => setState(() => _bookingForSelf = true),
                )),
                const SizedBox(width: 10),
                Expanded(child: _TypeBtn(
                  label: 'Other / Family', icon: Icons.group_rounded,
                  selected: !_bookingForSelf,
                  onTap: () => setState(() => _bookingForSelf = false),
                )),
              ]),
              const SizedBox(height: 14),

              // ── Self: show name + ID in one box ───────────────────────
              if (_bookingForSelf) ...[
                if (_selfLoading)
                  const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF045167))))
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5F3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF045167).withOpacity(0.3)),
                    ),
                    child: Row(children: [
                      Container(width: 40, height: 40,
                        decoration: const BoxDecoration(color: Color(0xFF045167), shape: BoxShape.circle),
                        child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 20)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          _selfName.isNotEmpty ? _selfName : 'Name not set',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF045167)),
                        ),
                        const SizedBox(height: 3),
                        Row(children: [
                          const Icon(Icons.badge_outlined, size: 13, color: Color(0xFF6B7280)),
                          const SizedBox(width: 4),
                          Text(
                            _selfId.isNotEmpty ? _selfId : 'ID not set in profile',
                            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
                          ),
                        ]),
                      ])),
                    ]),
                  ),
              ]

              // ── Other patient: first + last + ID ──────────────────────
              else ...[
                Row(children: [
                  Expanded(child: _field(_firstNameCtrl, 'First Name *', 'First', Icons.person_outline)),
                  const SizedBox(width: 10),
                  Expanded(child: _field(_lastNameCtrl, 'Last Name *', 'Last', Icons.person_outline)),
                ]),
                const SizedBox(height: 12),
                _field(_otherIdCtrl, 'National ID / Iqama *', '10-digit ID', Icons.badge_outlined,
                    type: TextInputType.number, maxLen: 10),
              ],
            ])),
            const SizedBox(height: 16),

            // ── Symptoms (optional) ────────────────────────────────────────
            _Card(title: 'Symptoms', subtitle: 'Optional', child: TextField(
              controller: _symptomsCtrl, maxLines: 3,
              decoration: _inputDeco('E.g., chest pain, high fever...'),
            )),
            const SizedBox(height: 16),

            // ── Pain level (optional) ──────────────────────────────────────
            _Card(title: 'Pain Level', subtitle: 'Optional',
              child: _painLevel == null
                ? GestureDetector(
                    onTap: () => setState(() => _painLevel = 5.0),
                    child: Container(
                      width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE5E7EB))),
                      child: const Column(children: [
                        Icon(Icons.touch_app_rounded, size: 24, color: Color(0xFF9CA3AF)),
                        SizedBox(height: 6),
                        Text('Tap to rate pain (1–10)', style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
                      ]),
                    ),
                  )
                : Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Text('None', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                      Column(children: [
                        Text('${_painLevel!.toInt()}',
                            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800,
                                color: _painLevel! >= 8 ? const Color(0xFFDC2626) : _painLevel! >= 5 ? const Color(0xFFF59E0B) : const Color(0xFF16A34A))),
                        Text(_painLevel! <= 3 ? 'Mild' : _painLevel! <= 6 ? 'Moderate' : 'Severe',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                      ]),
                      const Text('Worst', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                    ]),
                    SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: _painLevel! >= 8 ? const Color(0xFFDC2626) : _painLevel! >= 5 ? const Color(0xFFF59E0B) : const Color(0xFF16A34A),
                        inactiveTrackColor: const Color(0xFFE5E7EB),
                        thumbColor: const Color(0xFF045167),
                        overlayColor: const Color(0xFF045167).withOpacity(0.1),
                        trackHeight: 8,
                      ),
                      child: Slider(value: _painLevel!, min: 1, max: 10, divisions: 9,
                          onChanged: (v) => setState(() => _painLevel = v)),
                    ),
                    Align(alignment: Alignment.centerRight,
                        child: TextButton(onPressed: () => setState(() => _painLevel = null),
                            child: const Text('Clear', style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))))),
                  ]),
            ),
            const SizedBox(height: 16),

            // ── Can you walk? ──────────────────────────────────────────────
            _Card(title: 'Can you walk? *', child: Row(children: [
              Expanded(child: _YNBtn(label: 'Yes', selected: _canWalk == true, color: const Color(0xFF16A34A), onTap: () => setState(() => _canWalk = true))),
              const SizedBox(width: 10),
              Expanded(child: _YNBtn(label: 'No, need help', selected: _canWalk == false, color: const Color(0xFFDC2626), onTap: () => setState(() => _canWalk = false))),
            ])),
            const SizedBox(height: 16),

            // ── Difficulty breathing? ──────────────────────────────────────
            _Card(title: 'Difficulty breathing? *', child: Row(children: [
              Expanded(child: _YNBtn(label: 'Yes, struggling', selected: _difficultyBreathing == true, color: const Color(0xFFDC2626), onTap: () => setState(() => _difficultyBreathing = true))),
              const SizedBox(width: 10),
              Expanded(child: _YNBtn(label: 'No', selected: _difficultyBreathing == false, color: const Color(0xFF16A34A), onTap: () => setState(() => _difficultyBreathing = false))),
            ])),

            // Severity badge
            if (_canWalk != null && _difficultyBreathing != null) ...[
              const SizedBox(height: 16),
              _SeverityBadge(severity: _severity),
            ],

            // Error
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFFECACA))),
                child: Row(children: [
                  const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13, color: Color(0xFFDC2626)))),
                ]),
              ),
            ],
            const SizedBox(height: 100),
          ]),
        )),

        // ── Buttons ──────────────────────────────────────────────────────────
        Container(color: Colors.white, padding: const EdgeInsets.all(20),
          child: Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: _isLoading ? null : () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFE5E7EB)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 16)),
              child: const Text('Back', style: TextStyle(fontSize: 16, color: Color(0xFF6B7280))),
            )),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: ElevatedButton(
              onPressed: _isLoading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isCritical ? const Color(0xFFDC2626) : const Color(0xFF045167),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 16), elevation: 4,
              ),
              child: _isLoading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(_isCritical ? '🚨 Submit Emergency' : 'Submit & Book',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
            )),
          ]),
        ),
      ])),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  Widget _warnBanner() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12), border: const Border(left: BorderSide(color: Color(0xFFF2994A), width: 4))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFFF2994A)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
        Text('Medical Assessment', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFF2994A))),
        SizedBox(height: 4),
        Text('Helps staff prioritize your care. For life-threatening emergencies call 997 immediately.', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
      ])),
    ]),
  );

  Widget _criticalAlert() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFDC2626), width: 1.5)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.emergency_rounded, size: 22, color: Color(0xFFDC2626)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
        Text('⚠️ Critical — You will be fast-tracked', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
        SizedBox(height: 4),
        Text('If life-threatening, call 997 immediately.', style: TextStyle(fontSize: 12, color: Color(0xFF991B1B))),
      ])),
    ]),
  );

  Widget _field(TextEditingController ctrl, String label, String hint, IconData icon,
      {TextInputType? type, int? maxLen}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
      const SizedBox(height: 6),
      TextField(controller: ctrl, keyboardType: type, maxLength: maxLen,
        decoration: _inputDeco(hint, icon: icon)),
    ]);
  }

  InputDecoration _inputDeco(String hint, {IconData? icon}) => InputDecoration(
    hintText: hint, hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
    prefixIcon: icon != null ? Icon(icon, size: 18, color: const Color(0xFF6B7280)) : null,
    filled: true, fillColor: const Color(0xFFF9FAFB), counterText: '',
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF045167))),
  );
}

// ── Small type toggle button ──────────────────────────────────────────────────
class _TypeBtn extends StatelessWidget {
  final String label; final IconData icon; final bool selected; final VoidCallback onTap;
  const _TypeBtn({required this.label, required this.icon, required this.selected, required this.onTap});
  @override Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
    decoration: BoxDecoration(
      color: selected ? const Color(0xFFE8F5F3) : const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: selected ? const Color(0xFF045167) : const Color(0xFFE5E7EB), width: selected ? 2 : 1),
    ),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 18, color: selected ? const Color(0xFF045167) : const Color(0xFF9CA3AF)),
      const SizedBox(width: 6),
      Flexible(child: Text(label, textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? const Color(0xFF045167) : const Color(0xFF6B7280)))),
      if (selected) ...[const SizedBox(width: 4), const Icon(Icons.check_circle, size: 14, color: Color(0xFF045167))],
    ]),
  ));
}

// ── Yes/No button ─────────────────────────────────────────────────────────────
class _YNBtn extends StatelessWidget {
  final String label; final bool selected; final Color color; final VoidCallback onTap;
  const _YNBtn({required this.label, required this.selected, required this.color, required this.onTap});
  @override Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
    decoration: BoxDecoration(
      color: selected ? color : const Color(0xFFF3F4F6),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: selected ? color : const Color(0xFFE5E7EB), width: 1.5),
      boxShadow: selected ? [BoxShadow(color: color.withOpacity(0.25), blurRadius: 6, offset: const Offset(0,3))] : [],
    ),
    child: Center(child: Text(label, textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Colors.white : const Color(0xFF6B7280)))),
  ));
}

// ── Severity badge ────────────────────────────────────────────────────────────
class _SeverityBadge extends StatelessWidget {
  final String severity;
  const _SeverityBadge({required this.severity});
  @override Widget build(BuildContext context) {
    final isCrit = severity == 'critical'; final isMod = severity == 'moderate';
    final color = isCrit ? const Color(0xFFDC2626) : isMod ? const Color(0xFFF59E0B) : const Color(0xFF16A34A);
    final bg    = isCrit ? const Color(0xFFFEE2E2) : isMod ? const Color(0xFFFFFBEB) : const Color(0xFFDCFCE7);
    final icon  = isCrit ? Icons.priority_high_rounded : isMod ? Icons.warning_rounded : Icons.check_circle_outline_rounded;
    final label = isCrit ? 'Critical Priority — Fast-tracked' : isMod ? 'Moderate Priority' : 'Stable — Queue order';
    final sub   = isCrit ? 'You will be seen as soon as possible' : isMod ? 'Seen in order of severity' : 'Seen in queue order';
    return Container(padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.4))),
      child: Row(children: [
        Container(width: 34, height: 34, decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle), child: Icon(icon, color: color, size: 18)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 12, color: color.withOpacity(0.8))),
        ])),
      ]),
    );
  }
}

// ── Section card ──────────────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  final String title; final String? subtitle; final Widget child;
  const _Card({required this.title, required this.child, this.subtitle});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0,2))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF045167))),
      if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)))],
      const SizedBox(height: 14),
      child,
    ]),
  );
}