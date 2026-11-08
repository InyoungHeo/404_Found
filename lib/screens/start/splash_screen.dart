import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// 00 스플래시 (피그마 화면 00)
///
/// 앱을 켜면 1.5초 동안 보이고 로그인 화면으로 넘어간다.
/// (묶음 B에서 이미 로그인한 사람은 바로 팀 목록으로 보내도록 바꾼다)
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      // 화면이 아직 떠 있을 때만 이동한다.
      if (mounted) context.go(Routes.login);
    });
  }

  @override
  void dispose() {
    _timer?.cancel(); // 화면이 먼저 닫히면 타이머도 멈춘다.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 흰 타일 속 + 로고
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.add_rounded, size: 44, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'TeamA+',
              style: AppTextStyles.display28.copyWith(color: AppColors.textOnPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              '시험기간까지 챙기는 우리 팀플 매니저',
              style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textOnPrimarySub),
            ),
          ],
        ),
      ),
    );
  }
}
