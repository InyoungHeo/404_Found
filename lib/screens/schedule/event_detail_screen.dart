import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 21 일정 상세 (피그마 화면 21)
///
/// ⚠️ 아직 빈 화면이다. 피그마 21번 화면을 보고 내용을 채운다.
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.eventId});

  /// 일정 id
  final String eventId;

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '21',
      title: '일정 상세',
      description: '일정 종류 배지, 제목, 날짜·시간, 장소/링크, 메모, 반복, 만든 사람. 보기 전용 — 하단 "삭제" 하나, 위쪽 "수정"(→ 22).',
      links: [
        PlaceholderLink('수정 (22)', Routes.eventEdit(eventId)),
      ],
    );
  }
}
