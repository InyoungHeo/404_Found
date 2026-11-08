import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 26 알림 (피그마 화면 26)
///
/// ⚠️ 아직 빈 화면이다. 피그마 26번 화면을 보고 내용을 채운다.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '26',
      title: '알림',
      description: '오늘 / 이전으로 나눈 알림 목록(마감 리마인드, AI 제안 승인, 수정 요청, AI 평가 완료, 마감 지남). 안 읽은 알림은 점 표시. 위쪽 "모두 읽음".',
    );
  }
}
