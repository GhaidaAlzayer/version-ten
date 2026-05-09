// lib/screens/privacy_policy_screen.dart
// Standalone privacy policy screen — linked from profile page and register screen

import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  final bool showAcceptButton; // true when opened from register flow
  final VoidCallback? onAccept;

  const PrivacyPolicyScreen({
    super.key,
    this.showAcceptButton = false,
    this.onAccept,
  });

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
            const Text('Privacy Policy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
          ]),
        ),

        // Content
        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Logo + title
            Center(child: Column(children: [
              Container(width: 64, height: 64,
                decoration: BoxDecoration(color: const Color(0xFFE8F5F3), shape: BoxShape.circle),
                child: const Icon(Icons.privacy_tip_rounded, size: 34, color: Color(0xFF045167))),
              const SizedBox(height: 12),
              const Text('QLife Privacy Policy', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF045167))),
              const SizedBox(height: 4),
              const Text('Last updated: May 2026', style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
            ])),
            const SizedBox(height: 28),

            _Section(
              icon: Icons.shield_rounded,
              title: 'Our Commitment',
              body: 'QLife respects your privacy and is committed to protecting your personal data. This policy explains how we collect, use, and safeguard your information when you use our application.',
            ),
            const SizedBox(height: 20),

            _Section(
              icon: Icons.data_object_rounded,
              title: 'Data We Collect',
              body: 'We may collect the following basic information to provide our services:',
              bullets: [
                'Full name and National ID (for identity verification)',
                'Phone number and email address',
                'Location data (to find nearby hospitals)',
                'Booking details and triage information',
                'Device token (for push notifications)',
              ],
            ),
            const SizedBox(height: 20),

            _Section(
              icon: Icons.insights_rounded,
              title: 'How We Use Your Data',
              body: 'Your data is used exclusively to:',
              bullets: [
                'Estimate waiting times using our AI model',
                'Suggest suitable nearby hospitals',
                'Manage your appointments and queue position',
                'Send notifications about your booking status',
                'Improve the accuracy of our prediction system',
              ],
            ),
            const SizedBox(height: 20),

            _Section(
              icon: Icons.lock_rounded,
              title: 'Data Security',
              body: 'All data is securely stored using trusted cloud services (Firebase by Google). We use industry-standard encryption and security practices. We do not sell, rent, or share your personal information with third parties for commercial purposes.',
            ),
            const SizedBox(height: 20),

            _Section(
              icon: Icons.manage_accounts_rounded,
              title: 'Your Rights',
              body: 'You have the right to:',
              bullets: [
                'Access the personal data we hold about you',
                'Request correction of inaccurate data',
                'Request deletion of your account and data',
                'Withdraw consent at any time',
              ],
            ),
            const SizedBox(height: 20),

            _Section(
              icon: Icons.email_rounded,
              title: 'Contact Us',
              body: 'For any questions, concerns, or data requests regarding your privacy, please contact us at:\n\nqlife.121@gmail.com\n\nBy using QLife, you agree to this Privacy Policy.',
            ),
            const SizedBox(height: 30),

            // Last updated box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12),
                  border: const Border(left: BorderSide(color: Color(0xFF045167), width: 4))),
              child: const Text('This policy may be updated periodically. Continued use of QLife after changes constitutes acceptance of the updated policy.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF374151), height: 1.6)),
            ),

            if (showAcceptButton) const SizedBox(height: 100),
          ]),
        )),

        // Accept button (only shown from register flow)
        if (showAcceptButton)
          Container(
            color: Colors.white, padding: const EdgeInsets.all(20),
            child: SizedBox(width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: () { onAccept?.call(); Navigator.pop(context); },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF045167),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 3),
                child: const Text('I Agree & Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ),
      ])),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title, body;
  final List<String>? bullets;
  const _Section({required this.icon, required this.title, required this.body, this.bullets});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 36, height: 36,
          decoration: BoxDecoration(color: const Color(0xFFE8F5F3), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: const Color(0xFF045167))),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF045167)))),
      ]),
      const SizedBox(height: 12),
      Text(body, style: const TextStyle(fontSize: 14, color: Color(0xFF374151), height: 1.6)),
      if (bullets != null) ...[
        const SizedBox(height: 10),
        ...bullets!.map((b) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 6), child: CircleAvatar(radius: 3, backgroundColor: Color(0xFF045167))),
            const SizedBox(width: 10),
            Expanded(child: Text(b, style: const TextStyle(fontSize: 14, color: Color(0xFF374151), height: 1.5))),
          ]),
        )),
      ],
    ]),
  );
}