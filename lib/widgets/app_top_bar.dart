import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 화면 맨 위 제목 줄 (피그마 App Bar 컴포넌트, 높이 52).
///
/// 왼쪽은 세 가지 중 하나:
/// - 뒤로가기 화살표 (기본)
/// - 글자 버튼 (예: "취소")
/// - 없음
///
/// 사용 예:
/// ```dart
/// Scaffold(
///   appBar: AppTopBar(title: '업무 상세', actionText: '수정', onAction: _edit),
///   body: ...,
/// )
/// AppTopBar.cancel(title: '새 업무', onCancel: () => context.pop())
/// ```
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  /// 왼쪽에 뒤로가기 화살표가 있는 제목 줄
  const AppTopBar({
    super.key,
    this.title,
    this.subtitle,
    this.actionText,
    this.onAction,
    this.onBack,
    this.showBack = true,
    this.onMore,
    this.backgroundColor = AppColors.background,
  }) : leadingText = null;

  /// 왼쪽에 "취소" 같은 글자 버튼이 있는 제목 줄
  const AppTopBar.cancel({
    super.key,
    this.title,
    this.subtitle,
    this.actionText,
    this.onAction,
    VoidCallback? onCancel,
    String cancelText = '취소',
    this.backgroundColor = AppColors.background,
  })  : leadingText = cancelText,
        onBack = onCancel,
        onMore = null,
        showBack = true;

  /// 가운데 제목 (없으면 null)
  final String? title;

  /// 제목 아래 작은 글자 (예: 과제물 화면의 업무 이름). 없으면 null
  final String? subtitle;

  /// 오른쪽 글자 버튼 (예: "수정", "모두 읽음")
  final String? actionText;
  final VoidCallback? onAction;

  /// 오른쪽 끝 "···" 버튼을 눌렀을 때 할 일 (null이면 버튼 없음). 예: 업무 상세(11)의 삭제 메뉴
  final VoidCallback? onMore;

  /// 왼쪽 버튼을 눌렀을 때 할 일. null이면 이전 화면으로 돌아간다.
  final VoidCallback? onBack;

  /// false면 왼쪽 버튼을 숨긴다 (하단 탭 첫 화면 등)
  final bool showBack;

  /// 왼쪽 글자 버튼 글자 (null이면 화살표)
  final String? leadingText;

  final Color backgroundColor;

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) {
    // 왼쪽 버튼을 눌렀을 때: 따로 정한 일이 없으면 이전 화면으로
    void handleBack() {
      if (onBack != null) {
        onBack!();
      } else {
        Navigator.of(context).maybePop();
      }
    }

    Widget? leading;
    if (showBack) {
      leading = leadingText == null
          ? IconButton(
              onPressed: handleBack,
              icon: const Icon(Icons.chevron_left_rounded, size: 28),
              color: AppColors.textPrimary,
              tooltip: '뒤로',
            )
          : TextButton(
              onPressed: handleBack,
              child: Text(
                leadingText!,
                style: AppTextStyles.body14Medium.copyWith(color: AppColors.textSecondary),
              ),
            );
    }

    return Material(
      color: backgroundColor,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                // 왼쪽·오른쪽 칸 폭을 같게(96) 해서 제목이 정확히 가운데 오게 한다.
                SizedBox(
                  width: 96,
                  child: Align(alignment: Alignment.centerLeft, child: leading),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title ?? '',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.heading16,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (actionText != null)
                          Flexible(
                            child: TextButton(
                            onPressed: onAction,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            // 글자가 길어도 두 줄로 쪼개지지 않고 한 줄에 맞춰 줄어든다.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                actionText!,
                                maxLines: 1,
                                softWrap: false,
                                style: AppTextStyles.caption13Medium
                                    .copyWith(color: AppColors.secondary),
                              ),
                            ),
                          ),
                          ),
                        if (onMore != null)
                          IconButton(
                            onPressed: onMore,
                            tooltip: '더 보기',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.more_horiz_rounded, size: 22),
                            color: AppColors.textSecondary,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
