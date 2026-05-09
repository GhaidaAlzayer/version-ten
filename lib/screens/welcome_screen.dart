import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../widgets/status_bar.dart';
import '../widgets/welcome_logo.dart';
import 'login_screen.dart';

/// SCREEN 1: WELCOME SCREEN (EXACT LAYOUT)
/// Status bar 48px, logo 140x140, tagline, 3 feature cards, Get Started, footer.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 48),
                    Image.asset(
                   'assets/logo.png',
                    width: 140,
                   height: 140,
                   ),
                   

                    const SizedBox(height: 48),
                    // Tagline Section - margin-bottom: 48px
                    Text(
                      'Welcome to QLife',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryTeal,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your Smart Emergency Queue\nManagement System',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        color: AppColors.textGray,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 48),
                    // Feature Cards - 16px gap, margin-bottom: 48px
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          _FeatureCard(
                            icon: Icons.access_time,
                            title: 'Save Time',
                            description:
                                'Skip the waiting room and track your queue position in real-time',
                          ),
                          const SizedBox(height: 16),
                          _FeatureCard(
                            icon: Icons.local_hospital,
                            title: 'Multiple Hospitals',
                            description:
                                'Access emergency services across partner hospitals',
                          ),
                          const SizedBox(height: 16),
                          _FeatureCard(
                            icon: Icons.person_search,
                            title: 'Pre-Assessment',
                            description:
                                'Complete triage assessment before you arrive',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
            // Bottom Section - padding 24px
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const LoginScreen()),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryTeal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shadowColor: const Color(0x40045167),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Get Started',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Ministry of Health Approved • Saudi Arabia',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.gray400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryTeal.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 24, color: AppColors.primaryTeal),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryTeal,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textGray,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
