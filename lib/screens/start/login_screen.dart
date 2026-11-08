import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 01 로그인 (피그마 화면 01)
///
/// ⚠️ 아직 빈 화면이다. 피그마 01번 화면을 보고 내용을 채운다.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '01',
      title: '로그인',
      description: '로고, 이메일·비밀번호 입력, 비밀번호를 잊었어요, 로그인 버튼, Google로 로그인하기, 회원가입 링크. (묶음 B에서 Firebase 로그인 연결)',
      links: [
        PlaceholderLink('로그인 → 팀 목록 (03)', Routes.teams, replace: true),
        PlaceholderLink('회원가입 (02)', Routes.signup),
        PlaceholderLink('공통 부품 견본 (개발용)', Routes.gallery),
      ],
    );
  }
}
