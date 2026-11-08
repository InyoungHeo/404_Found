import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 19 팀원별 종합 점수 (피그마 화면 19)
///
/// ⚠️ 아직 빈 화면이다. 피그마 19번 화면을 보고 내용을 채운다.
class OverallScoreScreen extends StatelessWidget {
  const OverallScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '19',
      title: '팀원별 종합 점수',
      description: '팀 종합 점수 카드, 종합 점수 비교 막대 차트, 팀원별 종합 점수(마감 준수율 + AI 평가 점수 막대). 종합 = (마감 준수율 + AI 평가 점수) ÷ 2.',
    );
  }
}
