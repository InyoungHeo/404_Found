import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../services/team_service.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 05 초대 코드로 참여 (피그마 화면 05)
///
/// 03에서 입력한 초대 코드로 Firestore에서 팀을 찾아 보여 주고 참여를 확인한다.
/// - 찾는 중: 빙글빙글
/// - 못 찾음: "초대 코드를 찾을 수 없어요" + 다른 코드 입력하기
/// - 이미 참여 중: "이미 참여 중인 팀이에요" + 팀 홈으로
/// - 찾음: 팀 정보 카드 + "○○에 참여하기" (→ 06-1 이 팀에서 맡을 역할)
class TeamJoinScreen extends StatefulWidget {
  const TeamJoinScreen({super.key, this.code});

  /// 03에서 넘겨받은 초대 코드
  final String? code;

  @override
  State<TeamJoinScreen> createState() => _TeamJoinScreenState();
}

/// 찾은 팀 + 팀원 이름 {uid: 이름}
typedef _Found = ({Team team, Map<String, String> names});

class _TeamJoinScreenState extends State<TeamJoinScreen> {
  late final Future<_Found?> _lookup = _find();
  bool _joining = false;

  String get _code => (widget.code ?? '').trim().toUpperCase();

  Future<_Found?> _find() async {
    if (_code.isEmpty) return null;
    final team = await TeamService.findTeamByCode(_code);
    if (team == null) return null;
    return (team: team, names: await TeamService.memberNames(team.id));
  }

  Future<void> _join(Team team) async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      final joined = await TeamService.joinTeam(team);
      if (!mounted) return;
      // 다음: 06-1 이 팀에서 맡을 역할 확인
      context.push(Routes.teamRoles(joined.id));
    } catch (e) {
      debugPrint('팀 참여 오류: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError('참여하지 못했어요.', e))),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  void _openHome(Team team) {
    TeamStore.openTeam(team);
    context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: '팀 참여'),
      body: FutureBuilder<_Found?>(
        future: _lookup,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _Message(
              title: '팀을 찾지 못했어요',
              body: errorReason(snap.error!),
              onBack: () => context.pop(),
            );
          }
          final found = snap.data;
          if (found == null) {
            return _Message(
              title: '초대 코드를 찾을 수 없어요',
              body: '코드 $_code 인 팀이 없어요. 팀원에게 받은 6자리 코드를 다시 확인해 주세요.',
              onBack: () => context.pop(),
            );
          }
          final team = found.team;
          final alreadyIn = team.memberIds.contains(TeamService.myUid);
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  children: [
                    Text(alreadyIn ? '이미 참여 중인 팀이에요' : '이 팀에 참여할까요?', style: AppTextStyles.title22),
                    const SizedBox(height: 6),
                    Text(
                      '초대 코드 $_code 로 찾은 팀이에요',
                      style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    _TeamInfoCard(team: team, names: found.names),
                    const SizedBox(height: 16),
                    const AppNotice('참여하면 프로필에 등록한 선호 역할과 내 일정(내용은 비공개)이 팀원에게 보여요.'),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Column(
                    children: [
                      AppButton(
                        label: alreadyIn
                            ? '팀 홈으로'
                            : (_joining ? '참여하는 중...' : '${team.name}에 참여하기'),
                        expand: true,
                        onPressed: alreadyIn ? () => _openHome(team) : (_joining ? null : () => _join(team)),
                      ),
                      const SizedBox(height: AppSpacing.gap),
                      AppButton(
                        label: '다른 코드 입력하기',
                        style: AppButtonStyle.tonal,
                        expand: true,
                        onPressed: () => context.pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 못 찾았을 때 안내 + 돌아가기
class _Message extends StatelessWidget {
  const _Message({required this.title, required this.body, required this.onBack});

  final String title;
  final String body;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTextStyles.title22),
          const SizedBox(height: 8),
          Text(body, style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary)),
          const Spacer(),
          SafeArea(
            top: false,
            child: AppButton(label: '다른 코드 입력하기', expand: true, onPressed: onBack),
          ),
        ],
      ),
    );
  }
}

/// 팀 정보 카드: 팀 이름·과목 / 팀장 / 팀원 / 최종 마감
class _TeamInfoCard extends StatelessWidget {
  const _TeamInfoCard({required this.team, required this.names});

  final Team team;

  /// 팀원 이름 {uid: 이름} (Firestore teams/{teamId}/members)
  final Map<String, String> names;

  String _nameOf(String uid) => names[uid] ?? '팀원';

  /// 아바타에 넣을 글자: "팀원 C" → "C", "나" → "나"
  String _initialOf(String uid) {
    final name = _nameOf(uid);
    if (name.isEmpty) return '?';
    return name.startsWith('팀원 ') ? name.substring(3) : name.substring(0, 1);
  }


  @override
  Widget build(BuildContext context) {
    final short = team.name.length >= 2 ? team.name.substring(0, 2) : team.name;
    final label = AppTextStyles.body14.copyWith(color: AppColors.textSecondary);

    return AppCard(
      shadow: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: Text(
                    short,
                    style: AppTextStyles.heading16.copyWith(color: AppColors.textOnPrimary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(team.name, style: AppTextStyles.heading16),
                      const SizedBox(height: 2),
                      Text(
                        team.course ?? '',
                        style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          _InfoRow(
            label: '팀장',
            labelStyle: label,
            value: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppAvatar(_initialOf(team.ownerId)),
                const SizedBox(width: 6),
                Text(_nameOf(team.ownerId), style: AppTextStyles.body14Medium),
              ],
            ),
          ),
          _InfoRow(
            label: '팀원',
            labelStyle: label,
            value: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final uid in team.memberIds.take(3)) ...[
                  AppAvatar(_initialOf(uid)),
                  const SizedBox(width: 4),
                ],
                const SizedBox(width: 2),
                Text(
                  '${team.memberIds.length}명 참여 중',
                  style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (team.finalDueAt != null)
            _InfoRow(
              label: '최종 마감',
              labelStyle: label,
              value: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatMonthDayWeekday(team.finalDueAt!),
                    style: AppTextStyles.body14Medium,
                  ),
                  const SizedBox(width: 6),
                  AppBadge(dDayLabel(team.finalDueAt!)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 카드 안 한 줄: 왼쪽 이름표, 오른쪽 내용
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.labelStyle, required this.value});

  final String label;
  final TextStyle labelStyle;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: labelStyle),
          value,
        ],
      ),
    );
  }
}
