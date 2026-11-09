import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'onboarding_widgets.dart';

/// 06 온보딩 · 선호 역할 / 06-1 팀 참여 · 이 팀에서 맡을 역할 (피그마 화면 06, 06-1)
///
/// 한 화면으로 두 가지 경우를 처리한다.
/// - teamId가 없으면 **06 온보딩**: 회원가입 직후 한 번. 고른 역할이 내 기본 선호 역할이 된다.
/// - teamId가 있으면 **06-1 팀 역할 확인**: 팀을 만들거나(04) 참여할 때(05)마다.
///   지난번에 고른 역할이 미리 체크되어 있고, 고른 역할은 이 팀에서만 쓴다.
///   내 일정을 아직 입력하지 않았으면 07로, 입력했으면 08 팀 홈으로 간다.
///
/// 마이페이지(25)의 "선호 역할 수정"에서도 06을 연다.
/// TODO(묶음 B): 06 → users/{uid}.preferredRoles, 06-1 → projects/{id}/members/{uid}.skills 저장
class OnboardingRolesScreen extends StatefulWidget {
  const OnboardingRolesScreen({super.key, this.teamId});

  /// 06-1일 때 역할을 정할 팀 id (06 온보딩이면 null)
  final String? teamId;

  /// 역할 묶음 (피그마 06과 같은 순서)
  static const Map<String, List<String>> roleGroups = {
    '기획 · 관리': ['주제 기획', '일정 관리', '팀장 · 리더', '회의 진행 · 기록'],
    '조사 · 분석': ['자료조사', '설문 · 인터뷰', '통계 · 시각화', '데이터 분석', '데이터 수집 및 전처리'],
    '문서 · 제작': ['보고서 작성', 'PPT 제작', '디자인 · UI', '영상 편집'],
    '개발': ['프론트엔드', '백엔드 · DB', '앱 개발', 'AI · 모델링'],
    '발표 · 소통': ['발표', '질의응답', '교수님 · 외부 연락'],
  };

  @override
  State<OnboardingRolesScreen> createState() => _OnboardingRolesScreenState();
}

class _OnboardingRolesScreenState extends State<OnboardingRolesScreen> {
  bool get _isTeamMode => widget.teamId != null;

  // 06-1: 이 팀에서 이미 고른 역할이 있으면 그것, 없으면 내 기본 선호 역할을 미리 체크
  // 06: 내 기본 선호 역할 (마이페이지에서 수정할 때 그대로 보이게)
  late final Set<String> _selected = {
    ...(_isTeamMode
        ? (TempStore.teamRoles[widget.teamId] ?? TempStore.myRoles.value)
        : TempStore.myRoles.value),
  };

  void _toggle(String role) {
    setState(() {
      if (!_selected.remove(role)) _selected.add(role);
    });
  }

  void _next() {
    if (!_isTeamMode) {
      // 06 온보딩: 기본 선호 역할로 저장하고 07로
      TempStore.myRoles.value = _selected.toList();
      context.push(Routes.onboardingSchedule);
      return;
    }
    // 06-1: 이 팀에서만 쓰는 역할로 저장
    TempStore.teamRoles[widget.teamId!] = _selected.toList();
    // 처음 고른 역할이면 기본 선호 역할로도 기억해 둔다 (다음 팀에서 미리 체크되게)
    if (TempStore.myRoles.value.isEmpty) TempStore.myRoles.value = _selected.toList();

    if (TempStore.hasMySchedule) {
      context.go(Routes.home);
    } else {
      // 내 일정을 아직 안 넣었으면 07을 보여 주고, 끝나면 팀 홈으로
      context.push(Routes.onboardingScheduleThenHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamName = _isTeamMode ? TempStore.teamName(widget.teamId!) : null;

    return Scaffold(
      appBar: _isTeamMode
          ? const AppTopBar()
          : AppTopBar(
              actionText: '건너뛰기',
              onAction: () => context.push(Routes.onboardingSchedule),
            ),
      body: Column(
        children: [
          if (!_isTeamMode) const OnboardingProgress(step: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              children: [
                OnboardingTitle(
                  stepLabel: _isTeamMode ? '$teamName · 역할 확인' : '1 / 2 · 선택',
                  title: _isTeamMode
                      ? '이 팀에서 맡고 싶은\n역할은 뭔가요?'
                      : '팀플에서 주로 맡고 싶은\n역할은 뭔가요?',
                  subtitle: _isTeamMode
                      ? '지난번에 고른 역할을 미리 체크해 뒀어요 · 선택 ${_selected.length}개'
                      : '여러 개 골라도 돼요 · 선택 ${_selected.length}개',
                ),
                for (final group in OnboardingRolesScreen.roleGroups.entries) ...[
                  const SizedBox(height: 16),
                  Text(
                    group.key,
                    style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final role in group.value)
                        AppChip(
                          label: role,
                          selected: _selected.contains(role),
                          onTap: () => _toggle(role),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                AppNotice(
                  _isTeamMode
                      ? '이 팀에서만 적용돼요. 팀원에게 보이고, AI 업무 추천에 참고돼요.'
                      : 'AI가 업무를 추천할 때 참고만 해요. 실력 점수가 아니고, 프로필에서 언제든 바꿀 수 있어요.',
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: AppButton(
                label: _isTeamMode ? '이대로 시작하기' : '다음',
                onPressed: _next,
                expand: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
