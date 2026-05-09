import 'package:flutter/material.dart';
import '../constants/colors.dart';
import 'stat_badge.dart';

class HospitalCard extends StatelessWidget {
  final String name;
  final String address;
  final String distance;
  final Map<String, int> queueCounts;
  final VoidCallback onTap;

  const HospitalCard({
    super.key,
    required this.name,
    required this.address,
    required this.distance,
    required this.queueCounts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.primaryTeal.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.local_hospital,
                  color: AppColors.primaryTeal,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 14, color: AppColors.textGray),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            address,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textGray,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (queueCounts['stable'] != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: StatBadge(
                              label: 'Stable',
                              value: '${queueCounts['stable']}',
                              color: AppColors.triageGreen,
                            ),
                          ),
                        if (queueCounts['moderate'] != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: StatBadge(
                              label: 'Moderate',
                              value: '${queueCounts['moderate']}',
                              color: AppColors.triageOrange,
                            ),
                          ),
                        if (queueCounts['critical'] != null)
                          StatBadge(
                            label: 'Critical',
                            value: '${queueCounts['critical']}',
                            color: AppColors.triageRed,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    distance,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textGray,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textGray),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
