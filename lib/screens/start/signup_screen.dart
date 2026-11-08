import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 02 회원가입 (피그마 화면 02)
///
/// ⚠️ 아직 빈 화면이다. 피그마 02번 화면을 보고 내용을 채운다.
class SignupScreen extends StatelessWidget {
  const SignupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '02',
      title: '회원가입',
      description: '이름, 이메일(중복 확인), 비밀번호, 비밀번호 확인, 약관 동의 → 가입하기. (묶음 B에서 Firebase 연결)',
      links: [
        PlaceholderLink('가입하기 → 선호 역할 (06)', Routes.onboardingRoles, replace: true),
      ],
    );
  }
}
