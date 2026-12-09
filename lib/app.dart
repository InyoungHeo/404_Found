import 'package:flutter/material.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// 앱의 뿌리 위젯. 테마와 화면 이동(appRouter)을 연결한다.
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
