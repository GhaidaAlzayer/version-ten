import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Logo area 140x140. Use Image.asset('assets/logo.png') when logo.png exists.
/// This placeholder keeps exact layout when asset is missing.
class WelcomeLogo extends StatelessWidget {
  const WelcomeLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      decoration: BoxDecoration(
        color: AppColors.primaryTeal,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTeal.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Icon(
        Icons.local_hospital,
        size: 72,
        color: Colors.white,
      ),
    );
  }
}
