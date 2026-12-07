import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 25 마이페이지 (피그마 화면 25)
///
/// - 내 정보 (이름 · 이메일, 편집)
/// - 참여 중인 팀 (팀장 배지, 최종 마감 D-day)
/// - 선호 역할 ("팀원 보기 ›" → 25-1, "선호 역할 수정" → 06 수정 모드)
/// - 내 일정 (매주 반복 시간표 + 시험기간·특정 날짜, "수정" → 07 수정 모드)
/// - 설정: 일정 내용 공개 / 마감 리마인드 / 팀 변경·피드백 알림
/// - 지금 팀 나가기(25-2, 팀원) 또는 팀 삭제(25-3, 팀장만) → 확인 창(25-4 · 25-5) → 03 팀 목록
/// - 비밀번호 변경, 로그아웃, 회원 탈퇴
///
/// TODO(Firebase 연결 후): 내 일정·설정은 users/{uid}에서 읽고 저장 (로그아웃은 AuthService.signOut()으로 연결됨)
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TempStore.myName,
        TempStore.myEmail,
        TempStore.myRoles,
        TempStore.myWeeklyCells,
        TempStore.myPeriods,
        TempStore.myTeams,
        TempStore.showEventDetails,
        TempStore.remindDeadline,
        TempStore.notifyTeamChanges,
        TeamStore.events,
        TeamStore.team,
      ]),
      builder: (context, _) {
        return Scaffold(
          appBar: const AppTopBar(title: '마이페이지'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            // ⚠️ 카드 앞에 const를 붙이지 않는다.
            // const로 만든 부품은 "안 바뀌는 것"으로 여겨져서, 위 값이 바뀌어도 다시 그려지지 않는다.
            children: [
              _InfoCard(),
              const SizedBox(height: AppSpacing.gap),
              _TeamsCard(),
              const SizedBox(height: AppSpacing.gap),
              _RolesCard(),
              const SizedBox(height: AppSpacing.gap),
              _ScheduleCard(),
              const SizedBox(height: AppSpacing.gap),
              _SettingsCard(),
              const SizedBox(height: AppSpacing.gap),
              // 연 팀이 있을 때만: 팀원은 "나가기", 팀장은 "삭제"
              if (TeamStore.team.value.id.isNotEmpty) ...[
                _TeamLeaveCard(),
                const SizedBox(height: AppSpacing.gap),
              ],
              const _AccountCard(),
            ],
          ),
        );
      },
    );
  }
}

/// 짧은 안내 띄우기
void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// 내 정보 카드: 큰 아바타 / 이름 / 이메일 / 편집
class _InfoCard extends StatelessWidget {
  // const를 일부러 빼 둠 (값이 바뀌면 다시 그려져야 해서)
  // ignore: prefer_const_constructors_in_immutables
  _InfoCard();

  Future<void> _edit(BuildContext context) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (_) => const _NameSheet(),
    );
    if (name != null && name.isNotEmpty) TempStore.myName.value = name;
  }

  @override
  Widget build(BuildContext context) {
    final name = TempStore.myName.value;
    final email = TempStore.myEmail.value;
    return AppCard(
      shadow: false,
      child: Row(
        children: [
          AppAvatar(name.isEmpty ? '?' : name.substring(0, 1), size: AppAvatarSize.large),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppTextStyles.title18),
                Text(
                  email.isEmpty ? '이메일 없음' : email,
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          AppButton(
            label: '편집',
            style: AppButtonStyle.outline,
            size: AppButtonSize.small,
            onPressed: () => _edit(context),
          ),
        ],
      ),
    );
  }
}

/// 이름 바꾸기 바텀시트
class _NameSheet extends StatefulWidget {
  const _NameSheet();

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _name = TextEditingController(text: TempStore.myName.value);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 20, AppSpacing.screenH, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('내 정보 편집', style: AppTextStyles.heading16),
              const SizedBox(height: 16),
              AppInput(label: '이름', controller: _name),
              const SizedBox(height: 16),
              AppButton(
                label: '저장',
                expand: true,
                onPressed: () => Navigator.of(context).pop(_name.text.trim()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 카드 제목 줄 (제목 + 오른쪽 버튼)
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppTextStyles.heading16)),
        ?trailing,
      ],
    );
  }
}

/// 참여 중인 팀 카드
class _TeamsCard extends StatelessWidget {
  // const를 일부러 빼 둠 (값이 바뀌면 다시 그려져야 해서)
  // ignore: prefer_const_constructors_in_immutables
  _TeamsCard();

  @override
  Widget build(BuildContext context) {
    // 03에서 만들거나 참여한 팀. 없으면 지금 보고 있는 예시 팀을 보여 준다.
    final teams = TempStore.myTeams.value.isEmpty ? [TeamStore.team.value] : TempStore.myTeams.value;
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('참여 중인 팀', style: AppTextStyles.heading16),
              const SizedBox(width: 8),
              AppBadge('${teams.length}'),
            ],
          ),
          const SizedBox(height: 6),
          for (final team in teams)
            InkWell(
              onTap: () {
                TeamStore.openTeam(team);
                context.go(Routes.home);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(team.name, style: AppTextStyles.body14Medium)),
                    if (team.isLeader(TeamStore.myUid)) ...[
                      const AppBadge('팀장', tone: AppBadgeTone.navy),
                      const SizedBox(width: 6),
                    ],
                    if (team.finalDueAt != null) AppBadge(dDayLabel(team.finalDueAt!, today: TeamStore.today)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 선호 역할 카드
class _RolesCard extends StatelessWidget {
  // const를 일부러 빼 둠 (값이 바뀌면 다시 그려져야 해서)
  // ignore: prefer_const_constructors_in_immutables
  _RolesCard();

  @override
  Widget build(BuildContext context) {
    final roles = TempStore.myRoles.value;
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(
            '선호 역할',
            trailing: Material(
              color: AppColors.tint,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(Routes.memberRoles),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('팀원 보기', style: AppTextStyles.caption12Strong.copyWith(color: AppColors.secondary)),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.secondary),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (roles.isEmpty)
            Text('아직 고른 역할이 없어요', style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary))
          else
            Wrap(spacing: 6, runSpacing: 6, children: [for (final r in roles) AppBadge(r)]),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text('AI 역할 추천에 참고돼요',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
              ),
              TextButton(
                onPressed: () => context.push(Routes.editRoles),
                child: Text('선호 역할 수정', style: AppTextStyles.caption13Medium),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 내 일정 카드: 매주 반복 시간표(보기 전용) + 범례 + 시험기간·특정 날짜
class _ScheduleCard extends StatelessWidget {
  // const를 일부러 빼 둠 (값이 바뀌면 다시 그려져야 해서)
  // ignore: prefer_const_constructors_in_immutables
  _ScheduleCard();

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final cells = TempStore.myWeeklyCells.value;
    // 시험기간·특정 날짜: 온보딩(07)에서 넣은 기간 + 달력에 있는 내 하루 종일 일정 (같은 것은 한 번만)
    final periods = <Event>[
      ...TempStore.myPeriods.value,
      ...TeamStore.events.value.where((e) => e.ownerId == TeamStore.myUid && !e.isTeamEvent && e.allDay),
    ];
    final seen = <String>{};
    final unique = [
      for (final p in periods)
        if (seen.add('${p.title}${dateOnly(p.startAt)}')) p,
    ];
    // 범례: 칠한 칸에 실제로 있는 종류만
    final kinds = cells.values.toSet().toList();

    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTitle(
            '내 일정',
            trailing: TextButton(
              onPressed: () => context.push(Routes.editSchedule),
              child: Text('수정', style: AppTextStyles.caption13Medium.copyWith(color: AppColors.secondary)),
            ),
          ),
          Text('매주 반복 · 9시 ~ 자정', style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          if (cells.isEmpty)
            Text('아직 넣은 매주 일정이 없어요', style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary))
          else ...[
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Row(
                children: [
                  for (final d in _weekdays)
                    Expanded(
                      child: Text(d,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.micro11.copyWith(color: AppColors.textSecondary)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // onChanged가 없으면 보기 전용
            WeeklyScheduleGrid(cells: cells, rowHeight: 14, showLabels: false),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                for (final k in kinds)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: WeeklyScheduleGrid.colorsFor(k).$1,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(k, style: AppTextStyles.micro11.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
              ],
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.border),
          ),
          Text('시험기간 · 특정 날짜', style: AppTextStyles.body14Medium),
          const SizedBox(height: 8),
          if (unique.isEmpty)
            Text('없음', style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in unique)
                  AppBadge(
                    isSameDay(p.startAt, p.endAt)
                        ? '${p.title} ${p.startAt.month}/${p.startAt.day}'
                        : '${p.title} ${formatRange(p.startAt, p.endAt)}',
                    tone: AppBadgeTone.line,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 설정 카드: 스위치 3개
class _SettingsCard extends StatelessWidget {
  // const를 일부러 빼 둠 (값이 바뀌면 다시 그려져야 해서)
  // ignore: prefer_const_constructors_in_immutables
  _SettingsCard();

  @override
  Widget build(BuildContext context) {
    Widget row(String title, String subtitle, bool value, ValueChanged<bool> onChanged) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.body14Medium),
                    Text(subtitle, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              AppToggle(value: value, onChanged: onChanged),
            ],
          ),
        );

    return AppCard(
      shadow: false,
      child: Column(
        children: [
          row('일정 내용 공개', '끄면 팀원에게 "내용 비공개"로 보여요', TempStore.showEventDetails.value,
              TeamStore.setMyEventsPublic),
          const Divider(height: 1, color: AppColors.border),
          // 서버(users/{uid}.remindDeadline)에 저장 → 끄면 매일 9시 D-3·D-1·당일 알림이 안 온다 (지연 알림은 항상 감)
          row('마감 리마인드', 'D-3 · D-1 · 당일 · 지연', TempStore.remindDeadline.value, (v) async {
            try {
              await AuthService.setRemindDeadline(v);
            } catch (e) {
              debugPrint('마감 리마인드 저장 오류: $e');
              if (context.mounted) _snack(context, friendlyError('설정을 저장하지 못했어요.', e));
            }
          }),
          const Divider(height: 1, color: AppColors.border),
          // 서버(users/{uid}.notifyTeamChanges)에 저장 → 다시 로그인해도 유지, 끄면 팀원이 보낸 변경 알림을 숨김
          row('팀 변경 · 피드백 알림', '담당자·마감 변경, 수정 요청', TempStore.notifyTeamChanges.value, (v) async {
            try {
              await AuthService.setNotifyTeamChanges(v);
            } catch (e) {
              debugPrint('팀 변경 알림 저장 오류: $e');
              if (context.mounted) _snack(context, friendlyError('설정을 저장하지 못했어요.', e));
            }
          }),
        ],
      ),
    );
  }
}

/// 25-2 · 25-3 지금 팀 나가기 / 팀 삭제 카드
/// - 팀원: "[팀 이름]에서 나가기" → 25-4 확인 → 맡은 업무는 미배정, 내 개인 일정·팀원 정보 삭제
/// - 팀장: "[팀 이름] 삭제" → 25-5 확인 → 팀 문서 삭제 (하위 데이터는 서버가 정리)
/// 팀장은 나갈 수 없다 (팀장 넘기기 기능이 없어서).
class _TeamLeaveCard extends StatefulWidget {
  @override
  State<_TeamLeaveCard> createState() => _TeamLeaveCardState();
}

class _TeamLeaveCardState extends State<_TeamLeaveCard> {
  bool _working = false; // 처리 중에 또 누르는 것 방지

  Future<void> _confirm() async {
    if (_working) return;
    final team = TeamStore.team.value;
    final leader = TeamStore.iAmLeader;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text(
          leader ? "'${team.name}' 팀을 삭제할까요?" : "'${team.name}' 팀에서 나갈까요?",
          style: AppTextStyles.title18,
        ),
        content: Text(
          leader
              ? '팀원 모두에게서 팀이 사라지고 업무·일정·과제물·AI 평가·게시판이 모두 지워져요. '
                  '지운 팀은 되돌릴 수 없어요.'
              : '맡은 업무는 담당자 없음으로 바뀌고, 내 일정은 팀원에게 더 이상 보이지 않아요. '
                  '다시 들어오려면 초대 코드가 필요해요.',
          style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          AppButton(
            label: '취소',
            style: AppButtonStyle.outline,
            size: AppButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton(
            label: leader ? '삭제' : '나가기',
            style: AppButtonStyle.danger,
            size: AppButtonSize.small,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    // 끝나면 팀 데이터가 비워져서 이 카드가 화면에서 사라진다(mounted = false).
    // 그래서 화면 이동·안내에 쓸 것을 미리 꺼내 둔다.
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _working = true);
    try {
      if (leader) {
        await TeamStore.deleteCurrentTeam();
      } else {
        await TeamStore.leaveCurrentTeam();
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(leader ? '팀을 삭제했어요' : '팀에서 나왔어요'),
        ));
      router.go(Routes.teams); // 03 팀 목록 (go라서 뒤로가기로 지운 팀에 돌아오지 않는다)
    } catch (e) {
      debugPrint('팀 나가기·삭제 오류: $e');
      if (mounted) {
        _snack(context, friendlyError(leader ? '팀을 삭제하지 못했어요.' : '팀에서 나가지 못했어요.', e));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = TeamStore.team.value;
    final leader = TeamStore.iAmLeader;
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: InkWell(
        onTap: _working ? null : _confirm,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  leader ? '${team.name} 삭제' : '${team.name}에서 나가기',
                  style: AppTextStyles.body14Medium.copyWith(color: AppColors.alert),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

/// 계정 카드: 비밀번호 변경 / 로그아웃 + 회원 탈퇴
class _AccountCard extends StatelessWidget {
  const _AccountCard();

  /// 로그아웃 → 01 로그인 화면 (go라서 뒤로가기로 마이페이지에 돌아오지 않는다)
  Future<void> _logout(BuildContext context) async {
    try {
      await AuthService.signOut();
      if (context.mounted) context.go(Routes.login);
    } catch (e) {
      debugPrint('로그아웃 오류: $e');
      if (context.mounted) _snack(context, friendlyError('로그아웃하지 못했어요.', e));
    }
  }

  Future<void> _withdraw(BuildContext context) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 20, AppSpacing.screenH, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('정말 탈퇴할까요?', style: AppTextStyles.heading16),
              const SizedBox(height: 4),
              Text('내 정보와 개인 일정이 모두 지워져요. 팀 업무 기록은 남아요.',
                  style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              AppButton(
                label: '탈퇴',
                style: AppButtonStyle.danger,
                expand: true,
                onPressed: () => Navigator.of(sheet).pop(true),
              ),
              const SizedBox(height: 8),
              AppButton(
                label: '취소',
                style: AppButtonStyle.tonal,
                expand: true,
                onPressed: () => Navigator.of(sheet).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true && context.mounted) {
      // TODO(Firebase 연결 후): 계정 삭제 (FirebaseAuth currentUser.delete())
      _snack(context, '회원 탈퇴는 Firebase 연결 후에 동작해요');
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget link(String title, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(child: Text(title, style: AppTextStyles.body14Medium)),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
              ],
            ),
          ),
        );
    return Column(
      children: [
        AppCard(
          shadow: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Column(
            children: [
              link('비밀번호 변경', () => _snack(context, '비밀번호 변경은 Firebase 연결 후에 동작해요')),
              const Divider(height: 1, color: AppColors.border),
              // 진짜 로그아웃: Firebase·Google 로그아웃 + 앱 메모리 비우기 → 01 로그인 화면
              // (Firestore에 저장된 내 정보·팀은 그대로 남는다)
              link('로그아웃', () => _logout(context)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _withdraw(context),
          child: Text('회원 탈퇴', style: AppTextStyles.caption13Medium.copyWith(color: AppColors.alert)),
        ),
      ],
    );
  }
}
