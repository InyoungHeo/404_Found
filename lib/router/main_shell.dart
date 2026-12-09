import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/app_tab_bar.dart';

/// 하단 탭 5개 틀 (탭마다 화면 기록을 따로 가진다)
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
