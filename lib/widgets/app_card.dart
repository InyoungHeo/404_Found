import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// 흰 카드 (테두리 + 옅은 그림자, 모서리 16).
///
/// 화면 대부분의 묶음(진행률 카드, 이번 주 카드, 팀원 카드 등)이 이 모양이다.
/// 사용 예:
/// ```dart
/// AppCard(child: Text('전체 진행률'))
/// AppCard(onTap: () => context.push('/tasks/1'), child: ...)
/// ```
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.card),
    this.color = AppColors.white,
    this.onTap,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  /// 카드 전체를 눌렀을 때 할 일 (없으면 null)
  final VoidCallback? onTap;

  /// 그림자를 넣을지
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow ? AppShadows.card : null,
      ),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
