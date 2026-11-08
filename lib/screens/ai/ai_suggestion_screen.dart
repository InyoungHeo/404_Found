import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 24 AI 제안 승인 (피그마 화면 24)
///
/// ⚠️ 아직 빈 화면이다. 피그마 24번 화면을 보고 내용을 채운다.
class AiSuggestionScreen extends StatelessWidget {
  const AiSuggestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '24',
      title: 'AI 제안 승인',
      description: '"이렇게 바꿀까요?" 바텀시트: 항목 / 지금 / 제안 표, 이유, "승인하면 팀원에게 알림 · 팀장만 승인". 버튼: 취소 · 고쳐서 적용 · 승인.',
      links: [
        PlaceholderLink('고쳐서 적용 → 업무 수정 (10)', Routes.taskEdit(Routes.sampleId)),
      ],
    );
  }
}
