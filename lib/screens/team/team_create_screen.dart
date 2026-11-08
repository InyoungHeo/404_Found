import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 04 팀 만들기 (피그마 화면 04)
///
/// ⚠️ 아직 빈 화면이다. 피그마 04번 화면을 보고 내용을 채운다.
class TeamCreateScreen extends StatelessWidget {
  const TeamCreateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '04',
      title: '팀 만들기',
      description: '팀 이름·과목명·최종 마감일 입력 → 팀 만들기. 만들면 6자리 초대 코드와 "코드 복사" 버튼을 보여 준다. 만든 사람이 팀장.',
      links: [
        PlaceholderLink('팀 만들기 완료 → 팀 홈 (08)', Routes.home, replace: true),
      ],
    );
  }
}
