import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 20 일정 (피그마 화면 20)
///
/// ⚠️ 아직 빈 화면이다. 피그마 20번 화면을 보고 내용을 채운다.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '20',
      title: '일정',
      description: '월 달력: 팀 일정 날은 빨간 칸, 나·팀원 일정은 날짜 아래 점(사람별 색). 선택한 날짜의 일정 목록, 일정 겹침 주의, "AI에게 모두 되는 시간 찾기".',
      links: [
        PlaceholderLink('일정 상세 (21)', Routes.eventDetail(Routes.sampleId)),
        PlaceholderLink('일정 추가 (22)', Routes.eventNew),
        PlaceholderLink('AI에게 시간 찾기 (23)', Routes.ai, replace: true),
      ],
      isTab: true,
    );
  }
}
