import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 23 AI 도우미 (피그마 화면 23)
///
/// ⚠️ 아직 빈 화면이다. 피그마 23번 화면을 보고 내용을 채운다.
class AiAssistantScreen extends StatelessWidget {
  const AiAssistantScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '23',
      title: 'AI 도우미',
      description: '채팅 화면. 빠른 버튼(회의 잡기 · 역할 추천 · 진행 현황 요약) + 직접 입력. 바꾸기 전엔 항상 확인을 받는다.',
      links: [
        PlaceholderLink('지표 자세히 보기 (16)', Routes.metrics, replace: true),
        PlaceholderLink('팀 일정 추가 → 일정 (20)', Routes.schedule, replace: true),
        PlaceholderLink('AI 제안 승인 (24)', Routes.aiSuggestion),
      ],
      isTab: true,
    );
  }
}
