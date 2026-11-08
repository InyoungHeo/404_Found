import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 18 팀원별 AI 평가 점수 (피그마 화면 18)
///
/// ⚠️ 아직 빈 화면이다. 피그마 18번 화면을 보고 내용을 채운다.
class AiScoreScreen extends StatelessWidget {
  const AiScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '18',
      title: '팀원별 AI 평가 점수',
      description: '팀원별 평균 점수와 업무별 최신 점수(누르면 15 결과). 팀 평균 = 평가받은 모든 업무의 최신 점수 평균.',
      links: [
        PlaceholderLink('업무 평가 결과 (15)', Routes.evaluationResult(Routes.sampleId)),
      ],
    );
  }
}
