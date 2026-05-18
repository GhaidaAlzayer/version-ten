// lib/screens/chat/chat_page.dart
// Uses the QLife local chatbot API (trained TF-IDF model)
// No Claude API key needed — fully self-hosted on Render

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../constants/app_colors.dart';
import '../../services/notification_service.dart';
import 'select_hospital_screen.dart'; 

// ── Change to your Render URL ─────────────────────────────────────────────────
// Same server as main.py but on /chat endpoint
// If you add chatbot_api.py to the same Render service, the URL is:
const _kChatbotUrl = 'https://qlife-api.onrender.com/chat';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _ctrl       = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool  _isLoading  = false;
  bool  _showChips  = true;

  final _messages = <_Msg>[
    _Msg(
      text: "Hello! 👋 I'm QLife Assistant.\n\nI can help you with:\n• 🤒 Symptom assessment & first aid\n• 💊 Medication suggestions\n• 🚨 Emergency guidance\n• 🏥 How to use QLife\n\nDescribe your symptoms or ask anything!",
      isBot: true, time: DateTime.now(), severity: 'info', action: 'none',
    ),
  ];

  @override
  void dispose() { _ctrl.dispose(); _scrollCtrl.dispose(); super.dispose(); }

  void _scrollToBottom() => Future.delayed(const Duration(milliseconds: 120), () {
    if (mounted && _scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  });

  void _send(String text) {
    if (text.trim().isEmpty || _isLoading) return;
    final msg = text.trim();
    _ctrl.clear();
    setState(() {
      _messages.add(_Msg(text: msg, isBot: false, time: DateTime.now(), severity: 'info', action: 'none'));
      _isLoading = true;
      _showChips = false;
    });
    _scrollToBottom();
    _callChatbot(msg);
  }

  Future<void> _callChatbot(String text) async {
    try {
      final resp = await http.post(
        Uri.parse(_kChatbotUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'message': text, 'language': 'en'}),
      ).timeout(const Duration(seconds: 10));

      if (resp.statusCode == 200) {
        final data     = jsonDecode(resp.body);
        final response = data['response']   as String;
        final severity = data['severity']   as String;
        final action   = data['action']     as String;

        if (!mounted) return;
        setState(() {
          _messages.add(_Msg(text: response, isBot: true, time: DateTime.now(),
              severity: severity, action: action));
          _isLoading = false;
          _showChips = true;
        });
        _scrollToBottom();

        // Show action dialog after a short delay
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        if (action == 'emergency')       _showEmergencyDialog();
        else if (action == 'urgent')     _showUrgentDialog();
        else if (action == 'call_ambulance') _confirmAmbulance();

      } else {
        _addError('Connection issue (${resp.statusCode}). Please try again.');
      }
    } catch (e) {
      _addError('Could not connect. Check your internet connection.');
    }
  }

  void _addError(String msg) {
    if (!mounted) return;
    setState(() {
      _messages.add(_Msg(text: msg, isBot: true, time: DateTime.now(), severity: 'info', action: 'none'));
      _isLoading = false; _showChips = true;
    });
  }

  // ── Emergency dialog ───────────────────────────────────────────────────────
  void _showEmergencyDialog() => showDialog(
    context: context, barrierDismissible: false,
    builder: (_) => _ActionDialog(
      icon: Icons.emergency_rounded,
      iconColor: const Color(0xFFDC2626),
      title: '🚨 Emergency Detected',
      message: 'Your symptoms may require immediate medical attention.\n\nWhat would you like to do?',
      btn1Label: '🚑 Call Ambulance (997)',
      btn1Color: const Color(0xFFDC2626),
      btn2Label: '🏥 Book Urgent Queue',
      btn2Color: const Color(0xFF045167),
      onBtn1: () { Navigator.pop(context); _confirmAmbulance(); },
      onBtn2: () { Navigator.pop(context); _goToBooking(critical: true); },
      onDismiss: () {
        Navigator.pop(context);
        _addFollowUp('Understood. Monitor your symptoms closely. If they worsen, call 997 immediately. 🙏');
      },
    ),
  );

  // ── Urgent dialog ──────────────────────────────────────────────────────────
  void _showUrgentDialog() => showDialog(
    context: context, barrierDismissible: false,
    builder: (_) => _ActionDialog(
      icon: Icons.local_hospital_rounded,
      iconColor: const Color(0xFFF59E0B),
      title: '⚠️ Medical Attention Needed',
      message: 'Your symptoms suggest you should see a doctor soon.\n\nWould you like to book a queue at the nearest hospital?',
      btn1Label: '🏥 Book Queue Now',
      btn1Color: const Color(0xFF045167),
      btn2Label: 'Show me how',
      btn2Color: const Color(0xFF6B7280),
      onBtn1: () { Navigator.pop(context); _goToBooking(critical: false); },
      onBtn2: () {
        Navigator.pop(context);
        _addFollowUp('📋 To book a queue:\n1. Tap Home tab\n2. Tap Book Queue\n3. Choose a hospital\n4. Fill the triage form\n5. Submit — you\'ll get a live ticket! 🎟️');
      },
      onDismiss: () { Navigator.pop(context); setState(() => _showChips = true); },
    ),
  );

  // ── Ambulance confirmation ─────────────────────────────────────────────────
  void _confirmAmbulance() => showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Call 997?', style: TextStyle(fontWeight: FontWeight.w700)),
      content: const Text('This will dial Saudi Emergency Services (997) for an ambulance.\n\nOnly use this for life-threatening emergencies.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280)))),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(context);
            final uri = Uri(scheme: 'tel', path: '997');
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri);
              _addFollowUp('🚑 Calling 997 — Help is on the way.\n\n• Stay calm and stay on the line\n• Unlock your door if possible\n• Tell them your exact location\n• Do NOT eat or drink anything');
              await NotificationService.addNotification(
                type: 'emergency', title: '🚨 Ambulance Called via QLife',
                message: 'You requested emergency services (997) through QLife Assistant.',
              );
            }
          },
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          child: const Text('Call Now 📞', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );

  void _goToBooking({required bool critical}) {
    _addFollowUp(critical
        ? '🏥 Opening hospital selection. Choose the nearest hospital — your case will be marked as Critical Priority. Tip: pick the hospital with shortest wait time! ⚡'
        : '🏥 Opening hospital selection. Choose the nearest hospital to book your queue.');
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const SelectHospitalScreen()));
    });
  }

  void _addFollowUp(String text) {
    setState(() {
      _messages.add(_Msg(text: text, isBot: true, time: DateTime.now(), severity: 'info', action: 'none'));
      _showChips = true;
    });
    _scrollToBottom();
  }

  // ── Quick chips ────────────────────────────────────────────────────────────
  static const _chips = [
    ('🤒 I have a fever',        'i have a fever'),
    ('😮‍💨 Breathing difficulty', 'i have difficulty breathing'),
    ('💊 First aid tips',         'first aid tips for wounds'),
    ('🏥 How to book',            'how do i book a queue'),
    ('🤧 Cold & flu',             'i have cold and flu symptoms'),
    ('🤕 Headache',               'i have a headache'),
    ('🚑 Call ambulance?',        'when should i call an ambulance'),
    ('⏱️ Wait times',             'how does wait time work'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      body: SafeArea(child: Column(children: [

        // ── Header ────────────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF033D4E), Color(0xFF0891B2)],
                begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Row(children: [
            Container(width: 42, height: 42,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), shape: BoxShape.circle),
                child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('QLife Assistant', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
              Row(children: [
                Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle)),
                const SizedBox(width: 5),
                const Text('AI-powered health guide', style: TextStyle(fontSize: 12, color: Colors.white70)),
              ]),
            ])),
            GestureDetector(
              onTap: _showInfo,
              child: Container(width: 36, height: 36,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), shape: BoxShape.circle),
                  child: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20)),
            ),
          ]),
        ),

        // ── Messages ──────────────────────────────────────────────────────────
        Expanded(child: ListView.builder(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          itemCount: _messages.length + (_isLoading ? 1 : 0) + (_showChips && !_isLoading ? 1 : 0),
          itemBuilder: (_, i) {
            if (i < _messages.length) {
              final m = _messages[i];
              return m.isBot ? _BotBubble(msg: m) : _UserBubble(msg: m);
            }
            if (_isLoading && i == _messages.length) return const _TypingIndicator();
            return Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 16),
              child: Wrap(spacing: 8, runSpacing: 8,
                children: _chips.map((c) => _Chip(label: c.$1, onTap: () => _send(c.$2))).toList()),
            );
          },
        )),

        // ── Emergency call banner ─────────────────────────────────────────────
        GestureDetector(
          onTap: _confirmAmbulance,
          child: Container(
            width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 9),
            color: const Color(0xFFDC2626),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.emergency_rounded, color: Colors.white, size: 15),
              SizedBox(width: 7),
              Text('Life-threatening emergency? Tap to call 997',
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),

        // ── Input ─────────────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200))),
          child: Row(children: [
            Expanded(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(24)),
              child: TextField(
                controller: _ctrl, enabled: !_isLoading, maxLines: 3, minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero,
                  hintText: 'Describe your symptoms or ask anything...',
                  hintStyle: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                ),
                style: const TextStyle(fontSize: 15),
                onSubmitted: _send,
              ),
            )),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _isLoading ? null : () => _send(_ctrl.text),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: _isLoading ? const Color(0xFFE5E7EB) : const Color(0xFF045167),
                  shape: BoxShape.circle,
                  boxShadow: _isLoading ? [] : [BoxShadow(color: const Color(0xFF045167).withOpacity(0.35), blurRadius: 8, offset: const Offset(0, 3))],
                ),
                child: Icon(Icons.arrow_upward_rounded,
                    color: _isLoading ? const Color(0xFF9CA3AF) : Colors.white, size: 22),
              ),
            ),
          ]),
        ),
      ])),
    );
  }

  void _showInfo() => showModalBottomSheet(
    context: context, backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('About QLife Assistant', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
      const SizedBox(height: 16),
      ...['🤒 Assess symptoms and suggest home treatment',
          '💊 Recommend OTC medications for mild cases',
          '🚨 Detect emergencies → offer to call 997 or book urgent care',
          '🏥 Guide you through booking a queue',
          '📋 Answer questions about the QLife app',
          '🌐 Understands both English and Arabic',
      ].map((t) => Padding(padding: const EdgeInsets.only(bottom: 10),
          child: Text(t, style: const TextStyle(fontSize: 14, color: Color(0xFF374151), height: 1.4)))
      ),
      const SizedBox(height: 8),
      Container(padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
          child: const Text('⚠️ QLife Assistant does not diagnose diseases or replace a licensed doctor.',
              style: TextStyle(fontSize: 13, color: Color(0xFF92400E)))),
      const SizedBox(height: 8),
    ])),
  );
}

// ── Action dialog ─────────────────────────────────────────────────────────────
class _ActionDialog extends StatelessWidget {
  final IconData icon; final Color iconColor;
  final String title, message, btn1Label, btn2Label;
  final Color btn1Color, btn2Color;
  final VoidCallback onBtn1, onBtn2, onDismiss;
  const _ActionDialog({required this.icon, required this.iconColor, required this.title,
    required this.message, required this.btn1Label, required this.btn2Label,
    required this.btn1Color, required this.btn2Color,
    required this.onBtn1, required this.onBtn2, required this.onDismiss});

  @override Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 64, height: 64,
          decoration: BoxDecoration(color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: iconColor, size: 32)),
      const SizedBox(height: 16),
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF045167)), textAlign: TextAlign.center),
      const SizedBox(height: 10),
      Text(message, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280), height: 1.5), textAlign: TextAlign.center),
      const SizedBox(height: 20),
      SizedBox(width: double.infinity, height: 48,
          child: ElevatedButton(onPressed: onBtn1,
              style: ElevatedButton.styleFrom(backgroundColor: btn1Color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text(btn1Label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)))),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, height: 48,
          child: OutlinedButton(onPressed: onBtn2,
              style: OutlinedButton.styleFrom(side: BorderSide(color: btn2Color), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text(btn2Label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: btn2Color)))),
      const SizedBox(height: 6),
      TextButton(onPressed: onDismiss, child: const Text('Not now', style: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)))),
    ])),
  );
}

// ── Message model ─────────────────────────────────────────────────────────────
class _Msg {
  final String text, severity, action;
  final bool isBot; final DateTime time;
  const _Msg({required this.text, required this.isBot, required this.time, required this.severity, required this.action});
}

String _t(DateTime t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';

// ── Bot bubble ────────────────────────────────────────────────────────────────
class _BotBubble extends StatelessWidget {
  final _Msg msg; const _BotBubble({required this.msg});
  Color get _borderClr => msg.severity == 'emergency' ? const Color(0xFFDC2626) : msg.severity == 'urgent' ? const Color(0xFFF59E0B) : Colors.transparent;
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Container(width: 34, height: 34,
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF045167), Color(0xFF0891B2)]), shape: BoxShape.circle),
          child: const Icon(Icons.smart_toy_rounded, size: 18, color: Colors.white)),
      const SizedBox(width: 8),
      Flexible(child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(color: Colors.white,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(4), bottomRight: Radius.circular(18)),
            border: _borderClr != Colors.transparent ? Border.all(color: _borderClr, width: 1.5) : null,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0,2))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (msg.severity == 'emergency') _Badge(label: '🚨 Emergency Alert', color: const Color(0xFFDC2626), bg: const Color(0xFFFEE2E2)),
          if (msg.severity == 'urgent')    _Badge(label: '⚠️ See a Doctor Soon', color: const Color(0xFFF59E0B), bg: const Color(0xFFFFFBEB)),
          _MarkdownText(text: msg.text),
          const SizedBox(height: 4),
          Text(_t(msg.time), style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF))),
        ]),
      )),
    ]),
  );
}

class _Badge extends StatelessWidget {
  final String label; final Color color, bg;
  const _Badge({required this.label, required this.color, required this.bg});
  @override Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
  );
}

// ── User bubble ───────────────────────────────────────────────────────────────
class _UserBubble extends StatelessWidget {
  final _Msg msg; const _UserBubble({required this.msg});
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Flexible(child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF045167), Color(0xFF0891B2)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(msg.text, style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.5)),
          const SizedBox(height: 4),
          Text(_t(msg.time), style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.65))),
        ]),
      )),
    ]),
  );
}

// ── Markdown bold support ─────────────────────────────────────────────────────
class _MarkdownText extends StatelessWidget {
  final String text; const _MarkdownText({required this.text});
  @override Widget build(BuildContext context) {
    final parts = text.split('**');
    return RichText(text: TextSpan(children: [
      for (int i = 0; i < parts.length; i++)
        TextSpan(text: parts[i], style: TextStyle(fontSize: 14, color: const Color(0xFF1F2937), height: 1.55,
            fontWeight: i.isOdd ? FontWeight.w700 : FontWeight.normal)),
    ]));
  }
}

// ── Typing indicator ──────────────────────────────────────────────────────────
class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();
  @override State<_TypingIndicator> createState() => _TypingIndicatorState();
}
class _TypingIndicatorState extends State<_TypingIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Container(width: 34, height: 34,
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF045167), Color(0xFF0891B2)]), shape: BoxShape.circle),
          child: const Icon(Icons.smart_toy_rounded, size: 18, color: Colors.white)),
      const SizedBox(width: 8),
      Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: Colors.white,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(4), bottomRight: Radius.circular(18)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0,2))]),
        child: AnimatedBuilder(animation: _c, builder: (_, __) => Row(mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final v = ((_c.value * 3) - i).clamp(0.0, 1.0);
            final b = v < 0.5 ? v * 2 : (1 - v) * 2;
            return Transform.translate(offset: Offset(0, -6 * b),
                child: Container(margin: const EdgeInsets.symmetric(horizontal: 3), width: 8, height: 8,
                    decoration: BoxDecoration(color: const Color(0xFF045167).withOpacity(0.45), shape: BoxShape.circle)));
          }))),
      ),
    ]),
  );
}

// ── Quick chip ────────────────────────────────────────────────────────────────
class _Chip extends StatelessWidget {
  final String label; final VoidCallback onTap;
  const _Chip({required this.label, required this.onTap});
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF045167).withOpacity(0.2)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)]),
      child: Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF045167), fontWeight: FontWeight.w500)),
    ),
  );
}
