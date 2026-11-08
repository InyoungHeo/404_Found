import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 08 팀 홈 (피그마 화면 08)
///
/// ⚠️ 아직 빈 화면이다. 피그마 08번 화면을 보고 내용을 채운다.
class TeamHomeScreen extends StatelessWidget {
  const TeamHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '08',
      title: '팀 홈',
      description: '팀 이름·과목, 전체 진행률(완료 업무 ÷ 전체 업무), 이번 주 달력(팀 일정 빨간 칸, 팀원 일정 점), 담당 업무 2개, AI 제안 카드. 위쪽에 알림과 프로필.',
      links: [
        PlaceholderLink('업무 상세 (11)', Routes.taskDetail(Routes.sampleId)),
        PlaceholderLink('AI 제안 승인 (24)', Routes.aiSuggestion),
        PlaceholderLink('알림 (26)', Routes.notifications),
        PlaceholderLink('마이페이지 (25)', Routes.profile),
        PlaceholderLink('팀 목록으로 (03)', Routes.teams, replace: true),
      ],
      isTab: true,
    );
  }
}
