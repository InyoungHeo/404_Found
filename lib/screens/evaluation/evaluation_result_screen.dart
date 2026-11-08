import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 15 AI 평가 결과 (피그마 화면 15)
///
/// ⚠️ 아직 빈 화면이다. 피그마 15번 화면을 보고 내용을 채운다.
class EvaluationResultScreen extends StatelessWidget {
  const EvaluationResultScreen({super.key, required this.taskId});

  /// 업무 id
  final String taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '15',
      title: 'AI 평가 결과',
      description: '총점과 이전 버전 대비 변화, 기준별 점수·비중·근거 인용(쪽 번호), 근거 확인 필요 표시, "이렇게 고치면 점수가 올라가요" 제안, 확인 버튼.',
    );
  }
}
