import 'package:flutter/material.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// 앱의 뿌리 위젯.
///
/// 테마(색·글꼴)를 적용하고, 화면 지도(appRouter)를 연결한다.
/// 첫 화면은 00 스플래시이고, 1.5초 뒤 01 로그인으로 넘어간다.
/// 공통 부품 견본 화면은 로그인 화면의 "공통 부품 견본 (개발용)" 버튼으로 볼 수 있다.
class TeamAPlusApp extends StatelessWidget {
  const TeamAPlusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '팀에이쁠',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
    );
  }
}
