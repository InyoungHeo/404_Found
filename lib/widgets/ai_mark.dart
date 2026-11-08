import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// AI가 말하거나 제안할 때 붙이는 남색 네모 표시 (피그마 AI Mark 컴포넌트).
///
/// 사용 예: `const AiMark()`, `const AiMark(large: true)`
class AiMark extends StatelessWidget {
  const AiMark({super.key, this.large = false});

  /// false: 28x28 (작게), true: 36x36 (AI 제안 카드 등)
  final bool large;

  @override
  Widget build(BuildContext context) {
    final box = large ? 36.0 : 28.0;
    return Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(large ? 11 : 9),
      ),
      child: Icon(
        Icons.auto_awesome_outlined,
        size: large ? 20 : 16,
        color: AppColors.textOnPrimary,
      ),
    );
  }
}
