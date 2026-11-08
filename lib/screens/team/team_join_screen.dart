import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 05 초대 코드로 참여 (피그마 화면 05)
///
/// ⚠️ 아직 빈 화면이다. 피그마 05번 화면을 보고 내용을 채운다.
class TeamJoinScreen extends StatelessWidget {
  const TeamJoinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '05',
      title: '초대 코드로 참여',
      description: '초대 코드로 찾은 팀 정보(팀장, 팀원, 최종 마감) 확인 → 참여하기. 안내: 선호 역할과 내 일정(내용은 비공개)이 팀원에게 보여요.',
      links: [
        PlaceholderLink('참여하기 → 팀 홈 (08)', Routes.home, replace: true),
      ],
    );
  }
}
