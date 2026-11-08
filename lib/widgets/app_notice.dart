import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 안내 박스 종류 (피그마 Notice 컴포넌트의 Tone)
enum AppNoticeTone {
  /// 파란 안내 (i 아이콘)
  info,

  /// 빨간 주의 (! 아이콘) — 일정 겹침 등
  alert,
}

/// 아이콘 + 한두 줄 문구가 들어간 안내 박스.
///
/// 사용 예:
/// ```dart
/// const AppNotice('AI가 업무를 추천할 때 참고해요.')
/// const AppNotice('팀 일정이 팀원 B 일정과 겹쳐요', tone: AppNoticeTone.alert)
/// ```
class AppNotice extends StatelessWidget {
  const AppNotice(this.text, {super.key, this.tone = AppNoticeTone.info});

  final String text;
  final AppNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final isAlert = tone == AppNoticeTone.alert;
    final iconColor = isAlert ? AppColors.alert : AppColors.secondary;
    final textColor = isAlert ? AppColors.alert : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isAlert ? AppColors.alertBg : AppColors.tint,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isAlert ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
            size: 18,
            color: iconColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTextStyles.caption13Medium.copyWith(color: textColor)),
          ),
        ],
      ),
    );
  }
}
