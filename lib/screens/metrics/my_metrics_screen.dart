import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 16 나의 평가 지표 (피그마 화면 16)
///
/// ⚠️ 아직 빈 화면이다. 피그마 16번 화면을 보고 내용을 채운다.
class MyMetricsScreen extends StatelessWidget {
  const MyMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '16',
      title: '나의 평가 지표',
      description: '내 마감 준수율(→ 17), 내 AI 평가 점수와 업무별 점수(→ 18), 팀원별 업무량(완료/전체), "팀원 종합 점수 계산하기"(→ 19). 위쪽 "평가 기준 v2".',
      links: [
        PlaceholderLink('팀원별 마감 준수율 (17)', Routes.deadlineRate),
        PlaceholderLink('팀원별 AI 평가 점수 (18)', Routes.aiScores),
        PlaceholderLink('팀원별 종합 점수 (19)', Routes.overallScore),
      ],
      isTab: true,
    );
  }
}
