import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 화면 아래 하단 탭 5개 (피그마 Tab Bar 컴포넌트).
///
/// 순서: 0 홈 · 1 업무 · 2 AI · 3 일정 · 4 지표
/// 가운데 AI 탭은 네모 상자 안에 반짝 아이콘이 들어간 특별한 모양이다.
class AppTabBar extends StatelessWidget {
  const AppTabBar({super.key, required this.currentIndex, required this.onTap});

  /// 지금 선택된 탭 번호 (0~4)
  final int currentIndex;

  /// 탭을 눌렀을 때 그 탭 번호를 알려준다
  final ValueChanged<int> onTap;

  static const _items = [
    (label: '홈', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    (label: '업무', icon: Icons.check_box_outlined, activeIcon: Icons.check_box_rounded),
    (label: 'AI', icon: Icons.auto_awesome_outlined, activeIcon: Icons.auto_awesome),
    (label: '일정', icon: Icons.calendar_today_outlined, activeIcon: Icons.calendar_today_rounded),
    (label: '지표', icon: Icons.bar_chart_rounded, activeIcon: Icons.bar_chart_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _TabItem(
                    label: _items[i].label,
                    icon: currentIndex == i ? _items[i].activeIcon : _items[i].icon,
                    selected: currentIndex == i,
                    isAi: i == 2,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.isAi,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool isAi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textTertiary;

    // AI 탭: 40x32 상자. 선택되면 남색 상자 + 흰 아이콘, 아니면 연한 상자 + 남색 아이콘
    final Widget iconWidget = isAi
        ? Container(
            width: 40,
            height: 32,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Icon(
              icon,
              size: 20,
              color: selected ? AppColors.textOnPrimary : AppColors.primary,
            ),
          )
        : SizedBox(height: 32, child: Icon(icon, size: 24, color: color));

    return Semantics(
      button: true,
      selected: selected,
      label: '$label 탭',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.small),
        child: SizedBox(
          height: 52,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              const SizedBox(height: 2),
              Text(label, style: AppTextStyles.micro11.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
