import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 07 온보딩 · 내 일정 (피그마 화면 07)
///
/// ⚠️ 아직 빈 화면이다. 피그마 07번 화면을 보고 내용을 채운다.
class OnboardingScheduleScreen extends StatelessWidget {
  const OnboardingScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '07',
      title: '온보딩 · 내 일정',
      description: '매주 반복 일정을 시간표 칸에 드래그해서 칠하고, 시험기간 등 특정 날짜 일정을 추가한다. 팀원에게는 "내용 비공개" 일정으로 보인다.',
      links: [
        PlaceholderLink('완료 → 팀 목록 (03)', Routes.teams, replace: true),
      ],
    );
  }
}
