import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/app_tab_bar.dart';

/// 하단 탭이 붙은 화면의 바깥 틀.
///
/// 홈·업무·AI·일정·지표 5개 탭은 각자 따로 화면 기록을 가진다.
/// (업무 탭에서 화면을 옮긴 뒤 홈 탭에 갔다 와도 업무 탭이 그대로 남아 있다)
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  /// go_router가 넘겨주는 탭 관리자
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppTabBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(
          index,
          // 이미 선택된 탭을 다시 누르면 그 탭의 첫 화면으로 돌아간다.
          initialLocation: index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
