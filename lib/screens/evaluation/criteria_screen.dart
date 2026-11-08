import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 13 평가 기준 설정 (피그마 화면 13)
///
/// ⚠️ 아직 빈 화면이다. 피그마 13번 화면을 보고 내용을 채운다.
class CriteriaScreen extends StatelessWidget {
  const CriteriaScreen({super.key, required this.taskId});

  /// 업무 id
  final String taskId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '13',
      title: '평가 기준 설정',
      description: '항목·비중 목록(기본 항목 + 업무 요구사항에서 뽑은 항목), −/+ 로 비중 조절(합계 100%), 항목 직접 추가. 저장하면 새 버전(v3). 팀원 누구나 저장 가능, 바뀌면 팀원 모두에게 알림.',
    );
  }
}
