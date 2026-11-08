import 'package:flutter/material.dart';

import '../../router/routes.dart';
import '../common/placeholder_screen.dart';

/// 25 마이페이지 (피그마 화면 25)
///
/// ⚠️ 아직 빈 화면이다. 피그마 25번 화면을 보고 내용을 채운다.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      number: '25',
      title: '마이페이지',
      description: '프로필(이름·학교·학과·이메일), 참여 중인 팀, 선호 역할(팀원 보기 › / 선호 역할 수정), 내 일정, 알림 설정(일정 내용 공개, 마감 리마인드, 팀 변경·피드백), 비밀번호 변경, 로그아웃, 회원 탈퇴.',
      links: [
        PlaceholderLink('팀원 선호 역할 (25-1)', Routes.memberRoles),
        PlaceholderLink('선호 역할 수정 (06)', Routes.onboardingRoles),
        PlaceholderLink('로그아웃 → 로그인 (01)', Routes.login, replace: true),
      ],
    );
  }
}
