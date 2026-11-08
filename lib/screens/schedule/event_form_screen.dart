import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 22 일정 추가 · 수정 (피그마 화면 22)
///
/// ⚠️ 아직 빈 화면이다. 피그마 22번 화면을 보고 내용을 채운다.
class EventFormScreen extends StatelessWidget {
  const EventFormScreen({super.key, this.eventId});

  /// 일정 id (null이면 새 일정)
  final String? eventId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '22',
      title: eventId == null ? '일정 추가' : '일정 수정',
      description: '팀 일정 / 개인 일정 선택, 제목, 시작·종료, 반복. 팀원 일정과 겹치면 주의 + "다른 시간 찾기". eventId가 있으면 수정 화면(제목 "일정 수정", 내용 채워짐).',
    );
  }
}
