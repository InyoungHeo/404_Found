import 'package:flutter/material.dart';

import '../common/placeholder_screen.dart';

/// 25-1 팀원 선호 역할 (피그마 화면 25-1)
///
/// ⚠️ 아직 빈 화면이다. 피그마 25-1번 화면을 보고 내용을 채운다.
class MemberRolesScreen extends StatelessWidget {
  const MemberRolesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '25-1',
      title: '팀원 선호 역할',
      description: '팀원 카드마다 선호 역할·도구·남은 업무 수. "선호 역할은 각자 마이페이지에서 바꿀 수 있어요."',
    );
  }
}
