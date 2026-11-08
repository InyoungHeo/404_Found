import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 03 팀 목록 홈 (피그마 화면 03)
///
/// ⚠️ 아직 빈 화면이다. 피그마 03번 화면을 보고 내용을 채운다.
class TeamListScreen extends StatelessWidget {
  const TeamListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '03',
      title: '팀 목록 홈',
      description: '참여 중인 팀 목록. 팀이 없으면 "초대 코드로 참여하기 / 새 팀 만들기" 카드(03), 팀이 있으면 오늘 마감 요약 + 팀 카드 목록(03-1). 위쪽에 알림(종)과 프로필 버튼.',
      links: [
        PlaceholderLink('팀 열기 → 팀 홈 (08)', Routes.home, replace: true),
        PlaceholderLink('새 팀 만들기 (04)', Routes.teamCreate),
        PlaceholderLink('초대 코드로 참여 (05)', Routes.teamJoin),
        PlaceholderLink('알림 (26)', Routes.notifications),
        PlaceholderLink('마이페이지 (25)', Routes.profile),
      ],
    );
  }
}
