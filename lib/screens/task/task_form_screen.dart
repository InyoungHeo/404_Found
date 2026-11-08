import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 10 새 업무 · 수정 (피그마 화면 10)
///
/// ⚠️ 아직 빈 화면이다. 피그마 10번 화면을 보고 내용을 채운다.
class TaskFormScreen extends StatelessWidget {
  const TaskFormScreen({super.key, this.taskId});

  /// 업무 id (null이면 새 업무)
  final String? taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '10',
      title: taskId == null ? '새 업무' : '업무 수정',
      description: '업무명, 설명·요구사항(교수님 강조사항 포함), 담당자 선택 + "AI 추천 받기", 마감일, 리마인드(D-3·D-1·당일·지연) → 저장. taskId가 있으면 수정 화면.',
    );
  }
}
