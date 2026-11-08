import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 14 AI 평가 중 (피그마 화면 14)
///
/// ⚠️ 아직 빈 화면이다. 피그마 14번 화면을 보고 내용을 채운다.
class EvaluationProgressScreen extends StatelessWidget {
  const EvaluationProgressScreen({super.key, required this.taskId});

  /// 업무 id
  final String taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '14',
      title: 'AI 평가 중',
      description: '평가할 파일(방금 올린 파일), 적용할 기준(+ 기준 수정), 평가 원칙, 진행 단계(파일 읽기 → 기준별 채점 → 근거 정리). 끝나면 결과 화면으로 넘어간다.',
      links: [
        PlaceholderLink('결과 보기 (15)', Routes.evaluationResult(taskId), replace: true),
        PlaceholderLink('기준 수정 (13)', Routes.criteria(taskId)),
      ],
    );
  }
}
