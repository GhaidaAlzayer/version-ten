import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../constants/colors.dart';

class TicketCard extends StatelessWidget {
  final String ticketNumber;
  final String hospitalName;
  final String department;
  final String status;
  final String triageLevel;
  final int queuePosition;
  final int totalInQueue;
  final String estimatedWait;
  final VoidCallback? onViewDetails;
  final VoidCallback? onCancel;

  const TicketCard({
    super.key,
    required this.ticketNumber,
    required this.hospitalName,
    required this.department,
    required this.status,
    required this.triageLevel,
    required this.queuePosition,
    required this.totalInQueue,
    required this.estimatedWait,
    this.onViewDetails,
    this.onCancel,
  });

  Color get _triageColor {
    switch (triageLevel) {
      case 'critical':
        return AppColors.triageRed;
      case 'moderate':
        return AppColors.triageOrange;
      default:
        return AppColors.triageGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ticketNumber,
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderGray),
              ),
              child: QrImageView(
                data: ticketNumber,
                version: QrVersions.auto,
                size: 120,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            hospitalName,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          Text(
            department,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textGray,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatusBadge(status),
              const SizedBox(width: 8),
              _buildTriageBadge(),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _triageColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _triageColor.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Position: $queuePosition of $totalInQueue',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: totalInQueue > 0 ? queuePosition / totalInQueue : 0,
                    minHeight: 8,
                    backgroundColor: _triageColor.withOpacity(0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(_triageColor),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Estimated wait: $estimatedWait',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textGray,
                  ),
                ),
              ],
            ),
          ),
          if (onViewDetails != null || onCancel != null) ...[
            const SizedBox(height: 24),
            if (onViewDetails != null)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: onViewDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryTeal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('View Details'),
                ),
              ),
            if (onCancel != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel Ticket'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isWaiting = status == 'waiting';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (isWaiting ? AppColors.triageOrange : AppColors.info).withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isWaiting ? 'Waiting' : 'In Progress',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isWaiting ? AppColors.triageOrange : AppColors.info,
        ),
      ),
    );
  }

  Widget _buildTriageBadge() {
    String label;
    switch (triageLevel) {
      case 'critical':
        label = 'Critical';
        break;
      case 'moderate':
        label = 'Moderate';
        break;
      default:
        label = 'Stable';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _triageColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _triageColor,
        ),
      ),
    );
  }
}
