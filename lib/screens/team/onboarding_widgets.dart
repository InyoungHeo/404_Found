import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

// 온보딩(06·07)에서 같이 쓰는 작은 부품.

/// 위쪽 진행 막대 2칸. step=1이면 첫 칸만, step=2면 두 칸 모두 남색.
class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress({super.key, required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    Widget bar(bool filled) => Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: filled ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          bar(step >= 1),
          const SizedBox(width: 6),
          bar(step >= 2),
        ],
      ),
    );
  }
}

/// "1 / 2 · 선택" + 큰 제목 + 설명
class OnboardingTitle extends StatelessWidget {
  const OnboardingTitle({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.subtitle,
  });

  final String stepLabel;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          stepLabel,
          style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        Text(title, style: AppTextStyles.title22),
        const SizedBox(height: 6),
        Text(subtitle, style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}
