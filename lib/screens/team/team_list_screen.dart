import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../services/notification_service.dart';
import '../../services/team_service.dart';
import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';

/// 03 팀 목록 홈 (피그마 화면 03, 03-1)
///
/// - 팀이 없으면: 초대 코드 카드 + 새 팀 만들기 카드 (03)
/// - 팀이 있으면: 오늘 마감 요약 + 팀 카드 목록 + 초대 코드 칸 (03-1)
///
/// TODO(묶음 B): TempStore 대신 Firestore에서 "내가 속한 팀"을 불러오기
class TeamListScreen extends StatelessWidget {
  const TeamListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 꺼진 앱을 푸시로 켰다면, 로그인 후 여기(03)에 왔을 때 그 업무를 연다
    WidgetsBinding.instance.addPostFrameCallback((_) => NotificationService.openPendingPush());
    // 팀 목록이나 이름이 바뀌면 화면을 다시 그린다.
    return ValueListenableBuilder<List<Team>>(
      valueListenable: TempStore.myTeams,
      builder: (context, teams, _) {
        return ValueListenableBuilder<String>(
          valueListenable: TempStore.myName,
          builder: (context, name, _) => Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  _Header(name: name),
                  Expanded(
                    child: teams.isEmpty
                        ? _EmptyBody(name: name)
                        : _TeamsBody(name: name, teams: teams),
                  ),
                  if (teams.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      child: AppButton(
                        label: '새 팀 만들기',
                        icon: Icons.add_rounded,
                        expand: true,
                        onPressed: () => context.push(Routes.teamCreate),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 맨 위 줄: TeamA+ 글자 / 알림 종 / 프로필 아바타
class _Header extends StatelessWidget {
  const _Header({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(child: Text('TeamA+', style: AppTextStyles.title22)),
            // 안 읽은 알림(26)이 있으면 종 위에 빨간 점 — 알림이 오면 바로 다시 그린다
            ListenableBuilder(
              listenable: TeamStore.notifications,
              builder: (context, _) =>
                IconButton(
                  onPressed: () => context.push(Routes.notifications),
                  tooltip: '알림',
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.notifications_none_rounded, size: 24, color: AppColors.textPrimary),
                      if (TeamStore.unreadCount > 0)
                        Positioned(
                          right: 1,
                          top: 1,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.alert,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ),
            const SizedBox(width: 6),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.push(Routes.profile),
              child: AppAvatar(
                name.isEmpty ? '?' : name.substring(0, 1),
                size: AppAvatarSize.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 03: 아직 팀이 없을 때
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text('$name님,\n팀에 참여해 볼까요?', style: AppTextStyles.title22),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(20),
          shadow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('초대 코드로 참여하기', style: AppTextStyles.heading16),
              const SizedBox(height: 4),
              Text(
                '팀원에게 받은 6자리 코드를 입력하세요',
                style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              const _InviteCodeField(hint: '예: A7K2Q9', primaryButton: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(20),
          shadow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('새 팀 만들기', style: AppTextStyles.heading16),
              const SizedBox(height: 4),
              Text(
                '팀을 만들고 초대 코드로 팀원을 불러오세요. 만든 사람이 팀장이 돼요.',
                style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              AppButton(
                label: '새 팀 만들기',
                icon: Icons.add_rounded,
                style: AppButtonStyle.outline,
                expand: true,
                onPressed: () => context.push(Routes.teamCreate),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 03-1: 참여 중인 팀이 있을 때
class _TeamsBody extends StatelessWidget {
  const _TeamsBody({required this.name, required this.teams});

  final String name;
  final List<Team> teams;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        // 남색 인사 카드
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$name님, 안녕하세요',
                style: AppTextStyles.body14Medium.copyWith(color: AppColors.textOnPrimarySub),
              ),
              const SizedBox(height: 6),
              Text(
                _todayDueCount() == 0
                    ? '오늘 마감이\n없어요'
                    : '오늘 마감이\n${_todayDueCount()}개 있어요',
                style: AppTextStyles.title22.copyWith(color: AppColors.textOnPrimary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('참여 중인 팀 ${teams.length}', style: AppTextStyles.heading16),
        const SizedBox(height: 16),
        for (var i = 0; i < teams.length; i++) ...[
          _TeamCard(team: teams[i], highlight: i == 0),
          const SizedBox(height: AppSpacing.gap),
        ],
        const SizedBox(height: 4),
        const _InviteCodeField(hint: '초대 코드 6자리', primaryButton: false),
      ],
    );
  }
}

/// 팀 카드 한 장 (누르면 팀 홈으로)
class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.team, required this.highlight});

  final Team team;

  /// 첫 번째 팀은 남색 네모, 나머지는 연한 네모
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final isLeader = team.isLeader(TeamService.myUid ?? 'me');
    final parts = [
      if (team.course != null && team.course!.isNotEmpty) team.course!,
      '팀원 ${team.memberIds.length}명',
      if (isLeader) '팀장',
    ];
    // 팀 이름 앞 두 글자 (예: 404_FOUND → 40)
    final short = team.name.length >= 2 ? team.name.substring(0, 2) : team.name;

    return AppCard(
      shadow: false,
      // 고른 팀을 "지금 보는 팀"으로 정하고 팀 홈(08)으로
      onTap: () {
        TeamStore.openTeam(team);
        context.go(Routes.home);
      },
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlight ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Text(
              short,
              style: AppTextStyles.heading16.copyWith(
                color: highlight ? AppColors.textOnPrimary : AppColors.secondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(team.name, style: AppTextStyles.heading16, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  parts.join(' · '),
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (team.finalDueAt != null) ...[
            const SizedBox(width: 12),
            AppBadge(dDayLabel(team.finalDueAt!)),
          ],
        ],
      ),
    );
  }
}

/// 초대 코드 입력칸 + 참여 버튼.
/// 6자리를 맞게 넣으면 05 초대 코드 참여 화면으로 간다.
class _InviteCodeField extends StatefulWidget {
  const _InviteCodeField({required this.hint, required this.primaryButton});

  final String hint;

  /// true: 남색 버튼(03), false: 연한 버튼(03-1)
  final bool primaryButton;

  @override
  State<_InviteCodeField> createState() => _InviteCodeFieldState();
}

class _InviteCodeFieldState extends State<_InviteCodeField> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _join() {
    final error = validateInviteCode(_code.text);
    setState(() => _error = error);
    if (error != null) return;
    context.push(Routes.teamJoinWithCode(_code.text.trim().toUpperCase()));
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.primaryButton;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            style: AppTextStyles.body15,
            decoration: InputDecoration(
              hintText: widget.hint,
              errorText: _error,
              counterText: '', // 글자 수 표시(0/6)는 숨긴다
            ),
            onSubmitted: (_) => _join(),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: primary ? AppColors.primary : AppColors.tint,
          borderRadius: BorderRadius.circular(AppRadius.input),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _join,
            child: Container(
              width: 72,
              height: 52,
              alignment: Alignment.center,
              child: Text(
                '참여',
                style: AppTextStyles.body14Medium.copyWith(
                  color: primary ? AppColors.textOnPrimary : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 오늘 마감인 내 업무 수 (03-1 남색 카드)
int _todayDueCount() => TeamStore.tasks.value
    .where((t) =>
        t.assigneeId == TeamStore.myUid && !t.isDone && isSameDay(t.dueAt, TeamStore.today))
    .length;
