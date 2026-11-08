import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 11 업무 상세 (피그마 화면 11)
///
/// ⚠️ 아직 빈 화면이다. 피그마 11번 화면을 보고 내용을 채운다.
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  /// 업무 id
  final String taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '11',
      title: '업무 상세',
      description: '업무 이름, 담당자(변경 버튼), 마감, 설명. "담당자·마감을 바꾸면 팀원에게 알림이 가요". 아래 "과제물" 줄. 위쪽 "수정".',
      links: [
        PlaceholderLink('수정 (10)', Routes.taskEdit(taskId)),
        PlaceholderLink('과제물 (12)', Routes.submission(taskId)),
      ],
    );
  }
}
