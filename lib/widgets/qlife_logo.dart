import 'package:flutter/material.dart';
import '../constants/colors.dart';

class QLifeLogo extends StatelessWidget {
  final double size;
  final Color? color;

  const QLifeLogo({
    super.key,
    this.size = 100,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? AppColors.primaryTeal,
        borderRadius: BorderRadius.circular(size * 0.25),
        boxShadow: [
          BoxShadow(
            color: (color ?? AppColors.primaryTeal).withOpacity(0.3),
            blurRadius: size * 0.2,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.local_hospital,
            size: size * 0.5,
            color: Colors.white,
          ),
          Positioned(
            bottom: size * 0.15,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDot(size * 0.08),
                SizedBox(width: size * 0.05),
                _buildDot(size * 0.08),
                SizedBox(width: size * 0.05),
                _buildDot(size * 0.08),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.8),
        shape: BoxShape.circle,
      ),
    );
  }
}
