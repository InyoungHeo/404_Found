import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../logic/task_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 25-1 팀원 선호 역할 (피그마 화면 25-1)
///
/// 25 마이페이지 선호 역할 카드의 "팀원 보기 ›"로 들어온다.
/// 팀원마다 선호 역할 · 쓸 수 있는 도구 · 남은 업무 수. AI가 업무를 추천할 때 참고한다.
/// (주요 기능 2 "역할 분배"를 보여 주는 화면)
class MemberRolesScreen extends StatelessWidget {
  const MemberRolesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.members, TeamStore.tasks]),
      builder: (context, _) {
        final members = TeamStore.members.value;
        final tasks = TeamStore.tasks.value;
        return Scaffold(
          appBar: const AppTopBar(title: '팀원 선호 역할'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            children: [
              Text(
                '팀원들이 등록한 선호 역할과 쓸 수 있는 도구예요. AI가 업무를 추천할 때 참고해요.',
                style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              AppCard(
                shadow: false,
                child: Column(
                  children: [
                    for (var i = 0; i < members.length; i++) ...[
                      if (i > 0)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1, color: AppColors.border),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppAvatar(
                            members[i].name.startsWith('팀원 ') ? members[i].name.substring(3) : members[i].initial,
                            size: AppAvatarSize.medium,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(members[i].name, style: AppTextStyles.body14Medium)),
                                    Text('업무 ${remainingCount(tasks, members[i].uid)}개',
                                        style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (members[i].preferredRoles.isEmpty)
                                  Text('아직 고른 역할이 없어요',
                                      style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary))
                                else
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [for (final r in members[i].preferredRoles) AppBadge(r)],
                                  ),
                                if (members[i].tools.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(members[i].tools.join(' · '),
                                      style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const AppNotice('선호 역할은 각자 마이페이지에서 바꿀 수 있어요.'),
            ],
          ),
        );
      },
    );
  }
}
