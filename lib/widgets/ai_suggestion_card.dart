import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'ai_mark.dart';

/// AI 제안 카드 (누르면 24 AI 제안 승인)
class AiSuggestionCard extends StatelessWidget {
  const AiSuggestionCard({
    super.key,
    required this.text,
    this.label = 'AI 제안',
    this.onTap,
  });

  /// 제안 내용
  final String text;

  /// 위쪽 작은 제목
  final String label;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.button);
    return Material(
      color: AppColors.tint,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: AppColors.surface),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const AiMark(large: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.caption12Strong.copyWith(color: AppColors.secondary),
                    ),
                    const SizedBox(height: 2),
                    Text(text, style: AppTextStyles.caption13Medium),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.secondary),
            ],
          ),
        ),
      ),
    );
  }
}
