import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 배지 색 종류 (피그마 Badge 컴포넌트의 Tone)
enum AppBadgeTone {
  /// 남색 채움 — "팀장", "최신", "팀 일정"
  navy,

  /// 연한 남색 — 마감 "D-1", 개수 표시
  soft,

  /// 테두리만 — "의견", "v1"
  line,

  /// 빨강 — "수정 요청", "B 일정과 겹침"
  alert,
}

/// 작은 표시 배지 (높이 22).
///
/// 사용 예: `AppBadge('D-1')`, `AppBadge('팀장', tone: AppBadgeTone.navy)`
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.tone = AppBadgeTone.soft});

  final String label;
  final AppBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final Color? background;
    final Color foreground;
    Border? border;
    switch (tone) {
      case AppBadgeTone.navy:
        background = AppColors.primary;
        foreground = AppColors.textOnPrimary;
      case AppBadgeTone.soft:
        background = AppColors.surface;
        foreground = AppColors.secondary;
      case AppBadgeTone.line:
        background = null;
        foreground = AppColors.textSecondary;
        border = Border.all(color: AppColors.borderStrong);
      case AppBadgeTone.alert:
        background = AppColors.alertBg;
        foreground = AppColors.alert;
    }

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        border: border,
        borderRadius: BorderRadius.circular(AppRadius.badge),
      ),
      child: Text(label, style: AppTextStyles.caption12Strong.copyWith(color: foreground)),
    );
  }
}
