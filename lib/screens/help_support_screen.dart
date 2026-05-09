// lib/screens/help_support_screen.dart

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});
  @override State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  int? _openFaq;

  final _faqs = [
    (q: 'How do I book a queue?', a: 'Tap "Book Queue" on the home screen or go to "Select Emergency Room". Choose a hospital, complete the triage assessment, and tap Submit & Book. You\'ll receive a ticket with your estimated wait time.'),
    (q: 'Can I book for a family member?', a: 'Yes. In the triage assessment screen, tap "Other / Family" and enter their name and National ID. The booking will appear in your account.'),
    (q: 'How is the waiting time calculated?', a: 'QLife uses an AI model (XGBoost) trained on historical ER data. It considers your pain level, the current queue length, time of day, and the hospital\'s historical speed to estimate your wait.'),
    (q: 'Why did my estimated wait time change?', a: 'The wait time updates live whenever the queue changes — when new patients join, or when patients ahead of you are called in. This is normal and expected.'),
    (q: 'How do I cancel a booking?', a: 'Open your active ticket (My Tickets tab), scroll down and tap "Cancel Booking". Confirm in the dialog. Your position will be removed and other patients\' times will update accordingly.'),
    (q: 'What does each status mean?', a: '• Waiting: You are in the queue\n• Arrived: Staff has scanned your QR code at check-in\n• In Progress: You are currently being seen by a doctor\n• Completed: Your visit is done'),
    (q: 'What is the QR code for?', a: 'Show the QR code to hospital staff when you arrive. They will scan it to mark you as "Arrived" and confirm your booking in the system.'),
    (q: 'I missed my turn — what happens?', a: 'If you don\'t arrive within a reasonable time, staff may skip your ticket. You can cancel and rebook if needed.'),
    (q: 'How do I update my profile information?', a: 'Go to Profile → tap "Edit" next to Personal Information. You can update your name and phone number. National ID cannot be changed after registration.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(child: Column(children: [
        // Header
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(50)),
                  child: const Icon(Icons.arrow_back, size: 22, color: Color(0xFF045167))),
            ),
            const SizedBox(width: 14),
            const Text('Help & Support', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
          ]),
        ),

        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // Contact card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF045167), Color(0xFF0A96A0)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.support_agent_rounded, color: Colors.white, size: 28),
                  SizedBox(width: 12),
                  Text('Contact Support', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                ]),
                const SizedBox(height: 8),
                const Text('Our team is available to help you with any issues or questions.',
                    style: TextStyle(fontSize: 13, color: Colors.white70, height: 1.5)),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: _ContactBtn(
                    icon: Icons.email_rounded, label: 'Email Us',
                    onTap: () async {
                      final uri = Uri(scheme: 'mailto', path: 'qlife.121@gmail.com', query: 'subject=QLife Support Request');
                      if (await canLaunchUrl(uri)) await launchUrl(uri);
                    },
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: _ContactBtn(
                    icon: Icons.phone_rounded, label: 'Call 997',
                    onTap: () async {
                      final uri = Uri(scheme: 'tel', path: '997');
                      if (await canLaunchUrl(uri)) await launchUrl(uri);
                    },
                  )),
                ]),
              ]),
            ),
            const SizedBox(height: 24),

            // FAQ
            const Text('Frequently Asked Questions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
            const SizedBox(height: 12),

            ...List.generate(_faqs.length, (i) {
              final faq      = _faqs[i];
              final isOpen   = _openFaq == i;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isOpen ? const Color(0xFF045167).withOpacity(0.3) : const Color(0xFFE5E7EB)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Column(children: [
                  GestureDetector(
                    onTap: () => setState(() => _openFaq = isOpen ? null : i),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        Container(width: 28, height: 28,
                          decoration: BoxDecoration(color: const Color(0xFF045167).withOpacity(0.08), shape: BoxShape.circle),
                          child: Center(child: Text('${i+1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF045167))))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(faq.q, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                            color: isOpen ? const Color(0xFF045167) : const Color(0xFF374151)))),
                        Icon(isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                            color: const Color(0xFF9CA3AF), size: 22),
                      ]),
                    ),
                  ),
                  if (isOpen) Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(56, 0, 16, 16),
                    child: Text(faq.a, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280), height: 1.6)),
                  ),
                ]),
              );
            }),

            const SizedBox(height: 24),

            // Quick tips
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(14),
                  border: const Border(left: BorderSide(color: Color(0xFFF59E0B), width: 4))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.lightbulb_rounded, color: Color(0xFFF59E0B), size: 20),
                  SizedBox(width: 8),
                  Text('Quick Tips', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                ]),
                const SizedBox(height: 10),
                ...['Book in advance to avoid long waits during peak hours (4–8 PM)',
                    'Critical cases are always prioritized — pain level matters',
                    'Arrive before your estimated wait time expires',
                    'Turn on notifications to get live updates on your queue position',
                ].map((t) => Padding(padding: const EdgeInsets.only(bottom: 6), child:
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('• ', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold)),
                      Expanded(child: Text(t, style: const TextStyle(fontSize: 13, color: Color(0xFF92400E), height: 1.4))),
                    ]))),
              ]),
            ),

            const SizedBox(height: 20),

            // Email direct link
            Center(child: Column(children: [
              const Text('Still need help?', style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () async {
                  final uri = Uri(scheme: 'mailto', path: 'qlife.121@gmail.com');
                  if (await canLaunchUrl(uri)) await launchUrl(uri);
                },
                child: const Text('qlife.121@gmail.com',
                    style: TextStyle(fontSize: 14, color: Color(0xFF045167), fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: Color(0xFF045167))),
              ),
            ])),
            const SizedBox(height: 40),
          ]),
        )),
      ])),
    );
  }
}

class _ContactBtn extends StatelessWidget {
  final IconData icon; final String label; final VoidCallback onTap;
  const _ContactBtn({required this.icon, required this.label, required this.onTap});
  @override Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.4))),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    ),
  );
}
