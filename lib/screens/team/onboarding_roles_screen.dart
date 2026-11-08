import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 06 온보딩 · 선호 역할 (피그마 화면 06)
///
/// ⚠️ 아직 빈 화면이다. 피그마 06번 화면을 보고 내용을 채운다.
class OnboardingRolesScreen extends StatelessWidget {
  const OnboardingRolesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '06',
      title: '온보딩 · 선호 역할',
      description: '팀플에서 주로 맡고 싶은 역할을 칩으로 고른다(최대 3개). 기획·관리 / 조사·분석 / 문서·제작 / 개발 / 발표·소통. AI 업무 추천에 참고된다.',
      links: [
        PlaceholderLink('다음 → 내 일정 (07)', Routes.onboardingSchedule),
      ],
    );
  }
}
