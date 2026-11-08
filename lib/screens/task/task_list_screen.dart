import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 09 업무 (피그마 화면 09)
///
/// ⚠️ 아직 빈 화면이다. 피그마 09번 화면을 보고 내용을 채운다.
class TaskListScreen extends StatelessWidget {
  const TaskListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '09',
      title: '업무',
      description: '"할 일 / 완료" 세그먼트, "내 업무만" 토글, 업무 줄 목록(동그라미를 누르면 완료 처리, Firestore에 바로 반영), 오른쪽 아래 + 버튼.',
      links: [
        PlaceholderLink('업무 상세 (11)', Routes.taskDetail(Routes.sampleId)),
        PlaceholderLink('새 업무 (10)', Routes.taskNew),
      ],
      isTab: true,
    );
  }
}
