import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'ai_mark.dart';

/// AI 제안 카드 (피그마 AI Suggestion 컴포넌트).
///
/// 팀 홈 아래쪽 "나에게 업무가 몰려 있어요…" 카드처럼,
/// 누르면 AI 제안 승인(24) 화면으로 넘어가는 곳에 쓴다.
/// 사용 예:
/// ```dart
/// AiSuggestionCard(
///   text: '나에게 업무가 몰려 있어요. [자료 조사 정리]를 팀원 B에게 넘길까요?',
///   onTap: () => context.push('/ai/suggestion'),
/// )
/// ```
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
