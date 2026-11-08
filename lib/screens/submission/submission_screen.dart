import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 12 과제물 (피그마 화면 12)
///
/// ⚠️ 아직 빈 화면이다. 피그마 12번 화면을 보고 내용을 채운다.
class SubmissionScreen extends StatelessWidget {
  const SubmissionScreen({super.key, required this.taskId});

  /// 업무 id
  final String taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '12',
      title: '과제물',
      description: '상태 3가지를 한 화면에서 처리: 12 올리기 전(빈 업로드 카드) → 12-1 처음 올린 직후("AI 평가 받기") → 12-2 평가·피드백 있음(버전 선택, AI 점수, 피드백 댓글, 수정 요청·해결). 아래 댓글 입력창.',
      links: [
        PlaceholderLink('AI 평가 받기 (14)', Routes.evaluate(taskId)),
        PlaceholderLink('AI 평가 결과 (15)', Routes.evaluationResult(taskId)),
      ],
    );
  }
}
