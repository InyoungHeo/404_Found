import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../data/temp_store.dart';
import '../../router/routes.dart';
import '../../services/team_service.dart';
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
///
/// 저장 위치: 06 → users/{uid}.preferredRoles (TeamService.saveMyDefaultRoles),
///          06-1 → teams/{teamId}/members/{uid}.preferredRoles (TeamService.saveTeamRoles)
/// 06-1에서 처음 고른 역할은 기본 선호 역할(users)로도 저장한다.
class OnboardingRolesScreen extends StatefulWidget {
  const OnboardingRolesScreen({super.key, this.teamId, this.editMode = false});

  /// 06-1일 때 역할을 정할 팀 id (06 온보딩이면 null)
  final String? teamId;

  /// true: 25 마이페이지 "선호 역할 수정"으로 들어온 경우 — 저장하면 마이페이지로 돌아간다
  final bool editMode;

  /// 역할 묶음 (피그마 06과 같은 순서)
  static const Map<String, List<String>> roleGroups = {
    '조사 및 분석': ['자료 검색·수집', '사례·문제점 분석', '데이터 수집·정제', '데이터 시각화'],
    '기획 아이디어': ['아이디어·주제 기획', '계획·전략 수립'],
    '디자인 및 제작': ['화면·시각 디자인', '프로그램 개발', '산출물 구현'],
    '문서 및 PPT': ['보고서 작성', '회의록·자료 정리', 'PPT 제작'],
    '발표': ['발표'],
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
    if (widget.editMode) {
      // 25 마이페이지에서 수정: 기본 선호 역할을 바꾸고 돌아간다
      TeamStore.updateMyRoles(_selected.toList());
      _saveInBackground(TeamService.saveMyDefaultRoles(_selected.toList()));
      context.pop();
      return;
    }
    if (!_isTeamMode) {
      // 06 온보딩: 기본 선호 역할로 저장하고 07로
      TempStore.myRoles.value = _selected.toList();
      _saveInBackground(TeamService.saveMyDefaultRoles(_selected.toList()));
      context.push(Routes.onboardingSchedule);
      return;
    }
    // 06-1: 이 팀에서만 쓰는 역할로 저장
    TempStore.teamRoles[widget.teamId!] = _selected.toList();
    _saveInBackground(
      TeamService.saveTeamRoles(widget.teamId!, _selected.toList()),
    );
    // 처음 고른 역할이면 기본 선호 역할로도 기억해 둔다 (다음 팀에서 미리 체크되게)
    if (TempStore.myRoles.value.isEmpty) {
      TempStore.myRoles.value = _selected.toList();
      _saveInBackground(
        TeamService.saveMyDefaultRoles(_selected.toList()),
      ); // Firestore users에도 저장
    }
    // 방금 만들거나 참여한 팀을 "지금 보는 팀"으로 정한다 (08 팀 홈에 이 팀이 보이게)
    final team = TempStore.teamById(widget.teamId!);
    if (team != null) TeamStore.openTeam(team);

    if (TempStore.hasMySchedule) {
      context.go(Routes.home);
    } else {
      // 내 일정을 아직 안 넣었으면 07을 보여 주고, 끝나면 팀 홈으로
      context.push(Routes.onboardingScheduleThenHome);
    }
  }

  /// Firestore 저장은 화면을 기다리게 하지 않고 뒤에서 한다. 실패하면 안내만 띄운다.
  void _saveInBackground(Future<void> save) {
    final messenger = ScaffoldMessenger.of(context);
    save.catchError((Object e) {
      debugPrint('역할 저장 오류: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('역할을 저장하지 못했어요. 인터넷 연결을 확인해 주세요.')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final teamName = _isTeamMode ? TempStore.teamName(widget.teamId!) : null;

    return Scaffold(
      appBar: widget.editMode
          ? const AppTopBar(title: '선호 역할 수정')
          : _isTeamMode
          ? const AppTopBar()
          : AppTopBar(
              actionText: '건너뛰기',
              onAction: () => context.push(Routes.onboardingSchedule),
            ),
      body: Column(
        children: [
          if (!_isTeamMode && !widget.editMode)
            const OnboardingProgress(step: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              children: [
                OnboardingTitle(
                  // 06-1: 팀 이름 · 역할 확인 / 06 온보딩: 1 / 2 · 선택 / 25에서 수정: 숨김
                  stepLabel: _isTeamMode
                      ? '$teamName · 역할 확인'
                      : (widget.editMode ? null : '1 / 2 · 선택'),
                  title: _isTeamMode
                      ? '이 팀에서 맡고 싶은\n역할은 뭔가요?'
                      : '팀플에서 주로 맡고 싶은\n역할은 뭔가요?',
                  subtitle: _isTeamMode
                      ? '지난번에 고른 역할을 미리 체크해 뒀어요 · 선택 ${_selected.length}개'
                      : '여러 개 골라도 돼요 · 선택 ${_selected.length}개',
                ),
                for (final group
                    in OnboardingRolesScreen.roleGroups.entries) ...[
                  const SizedBox(height: 16),
                  Text(
                    group.key,
                    style: AppTextStyles.caption13Medium.copyWith(
                      color: AppColors.textSecondary,
                    ),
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
                label: widget.editMode
                    ? '저장'
                    : (_isTeamMode ? '이대로 시작하기' : '다음'),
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
