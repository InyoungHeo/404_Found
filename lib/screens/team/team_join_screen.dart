import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 05 초대 코드로 참여 (피그마 화면 05)
///
/// 03에서 입력한 초대 코드로 찾은 팀 정보를 보여 주고 참여를 확인한다.
/// TODO(묶음 B): Firestore에서 초대 코드로 팀 찾기, 못 찾으면 안내, 참여 시 memberIds에 추가
class TeamJoinScreen extends StatelessWidget {
  const TeamJoinScreen({super.key, this.code});

  /// 03에서 넘겨받은 초대 코드 (없으면 예시 팀)
  final String? code;

  @override
  Widget build(BuildContext context) {
    final inviteCode = code ?? TempStore.sampleTeam.inviteCode;
    final team = TempStore.findTeamByCode(inviteCode);

    return Scaffold(
      appBar: const AppTopBar(title: '팀 참여'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                Text('이 팀에 참여할까요?', style: AppTextStyles.title22),
                const SizedBox(height: 6),
                Text(
                  '초대 코드 $inviteCode 로 찾은 팀이에요',
                  style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                _TeamInfoCard(team: team),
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
                    label: '${team.name}에 참여하기',
                    expand: true,
                    onPressed: () {
                      TempStore.joinTeam(team);
                      // 다음: 06-1 이 팀에서 맡을 역할 확인
                      context.push(Routes.teamRoles(team.id));
                    },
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
      ),
    );
  }
}

/// 팀 정보 카드: 팀 이름·과목 / 팀장 / 팀원 / 최종 마감
class _TeamInfoCard extends StatelessWidget {
  const _TeamInfoCard({required this.team});

  final Team team;

  String _nameOf(String uid) => TempStore.memberNames[uid] ?? uid;

  /// 아바타에 넣을 글자: "팀원 C" → "C", "나" → "나"
  String _initialOf(String uid) {
    final name = _nameOf(uid);
    return name.isEmpty ? '?' : name.substring(name.length - 1);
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
