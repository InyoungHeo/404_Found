import 'package:flutter/material.dart';

import 'screens/dev/component_gallery_screen.dart';
import 'theme/app_theme.dart';

/// 앱의 뿌리 위젯.
///
/// 테마(색·글꼴)를 적용하고 첫 화면을 정한다.
/// ※ 지금(확인 1 단계)은 공통 부품 견본 화면이 첫 화면이다.
///   다음 단계에서 화면 이동(go_router)을 붙이면 스플래시(00)가 첫 화면이 된다.
class TeamAPlusApp extends StatelessWidget {
  const TeamAPlusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '팀에이쁠',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const ComponentGalleryScreen(),
    );
  }
}
