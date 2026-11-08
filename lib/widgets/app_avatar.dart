import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 아바타 크기 (피그마 Avatar 컴포넌트의 Size)
enum AppAvatarSize {
  /// 28 — 목록 안 작은 표시
  small,

  /// 36 — 팀원 카드
  medium,

  /// 64 — 마이페이지 프로필
  large,
}

/// 이름 첫 글자를 보여 주는 동그란 아바타.
///
/// 사용 예: `AppAvatar('나')`, `AppAvatar('B', size: AppAvatarSize.medium)`
class AppAvatar extends StatelessWidget {
  const AppAvatar(this.label, {super.key, this.size = AppAvatarSize.small});

  /// 동그라미 안 글자 (보통 이름 첫 글자)
  final String label;
  final AppAvatarSize size;

  @override
  Widget build(BuildContext context) {
    final (double diameter, TextStyle style) = switch (size) {
      AppAvatarSize.small => (28.0, AppTextStyles.micro11),
      AppAvatarSize.medium => (36.0, AppTextStyles.caption12Strong),
      AppAvatarSize.large => (64.0, AppTextStyles.title22),
    };

    return Container(
      width: diameter,
      height: diameter,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
      child: Text(
        label,
        style: style.copyWith(color: AppColors.secondary),
        maxLines: 1,
        overflow: TextOverflow.clip,
      ),
    );
  }
}
