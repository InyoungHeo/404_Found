import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 버튼 종류 (피그마 Button 컴포넌트의 Style)
enum AppButtonStyle {
  /// 남색 채움 — 가장 중요한 동작 (저장, 다음, 승인)
  primary,

  /// 흰 바탕 + 남색 테두리 — 두 번째 동작 (고쳐서 적용, 해결로 표시)
  outline,

  /// 연한 남색 채움 — 가벼운 동작 (취소, 다른 코드 입력하기)
  tonal,

  /// 흰 바탕 + 빨간 글자 — 삭제 등 되돌리기 어려운 동작
  danger,
}

/// 버튼 크기 (피그마 Button 컴포넌트의 Size)
enum AppButtonSize {
  /// 높이 52 — 화면 아래 큰 버튼
  large,

  /// 높이 38 — 카드 안 작은 버튼
  small,
}

/// 앱 공통 버튼.
///
/// 사용 예:
/// ```dart
/// AppButton(label: '저장', onPressed: _save, expand: true)
/// AppButton(label: '삭제', style: AppButtonStyle.danger, onPressed: _delete)
/// AppButton(label: '기간 추가', icon: Icons.add, size: AppButtonSize.small, style: AppButtonStyle.outline, onPressed: () {})
/// ```
/// onPressed에 null을 넣으면 흐리게 보이고 눌리지 않는다.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = AppButtonStyle.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.expand = false,
  });

  /// 버튼 글자
  final String label;

  /// 눌렀을 때 할 일 (null이면 비활성)
  final VoidCallback? onPressed;

  final AppButtonStyle style;
  final AppButtonSize size;

  /// 글자 왼쪽 아이콘 (없으면 null)
  final IconData? icon;

  /// true면 가로를 꽉 채운다 (화면 아래 큰 버튼)
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final isLarge = size == AppButtonSize.large;
    final radius = BorderRadius.circular(isLarge ? AppRadius.button : AppRadius.small);

    // 종류별 배경색, 글자색, 테두리
    final Color background;
    final Color foreground;
    BorderSide border = BorderSide.none;
    switch (style) {
      case AppButtonStyle.primary:
        background = AppColors.primary;
        foreground = AppColors.textOnPrimary;
      case AppButtonStyle.outline:
        background = AppColors.white;
        foreground = AppColors.primary;
        border = const BorderSide(color: AppColors.primary, width: 1.2);
      case AppButtonStyle.tonal:
        background = AppColors.tint;
        foreground = AppColors.textPrimary;
      case AppButtonStyle.danger:
        background = AppColors.white;
        foreground = AppColors.alert;
        border = const BorderSide(color: AppColors.borderStrong);
    }

    final textStyle = (isLarge ? AppTextStyles.heading16 : AppTextStyles.caption13Medium)
        .copyWith(color: foreground);

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: isLarge ? 20 : 16, color: foreground),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(label, style: textStyle, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    final button = Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(borderRadius: radius, side: border),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: isLarge ? 52 : 38,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: isLarge ? 20 : 14),
              child: content,
            ),
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
