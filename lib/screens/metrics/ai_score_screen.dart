import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../logic/metrics_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'metrics_widgets.dart';

/// 18 팀원별 AI 평가 점수 (피그마 화면 18) — 팀원 모두가 볼 수 있다.
///
/// - 팀 평균 (평가받은 모든 업무의 최신 점수 평균)
/// - 팀원 카드 (낮은 순): 평균 점수 / 막대 / 업무별 점수 (누르면 15 평가 결과)
/// - 계산식 안내
class AiScoreScreen extends StatelessWidget {
  const AiScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.tasks, TeamStore.members, TeamStore.evaluations]),
      builder: (context, _) {
        final tasks = TeamStore.tasks.value;
        final evaluations = TeamStore.evaluations.value;
        final all = taskScores(tasks, evaluations);
        final teamAverage = averageScore(all);
        final metrics = sortLowFirst(
          allMemberMetrics(TeamStore.members.value, tasks, evaluations, TeamStore.now),
          (m) => m.aiAverage,
        );

        return Scaffold(
          appBar: const AppTopBar(title: 'AI 평가 점수'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            children: [
              AppCard(
                shadow: false,
                color: AppColors.tint,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Text('팀 평균', style: AppTextStyles.body14Medium)),
                    Text(
                      teamAverage == null ? '아직 평가받은 업무가 없어요' : '평가받은 업무 ${all.length}개 · ',
                      style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                    ),
                    if (teamAverage != null) Text('$teamAverage점', style: AppTextStyles.heading16),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              for (final m in metrics) ...[
                _MemberCard(metrics: m),
                const SizedBox(height: AppSpacing.gap),
              ],
              const AppNotice(
                '팀원 평균 = 그 팀원이 맡은 업무들의 최신 AI 점수 평균이에요(다시 평가하면 최신 점수만 반영). '
                '서로 비교하는 점수가 아니라 고칠 점을 찾는 참고용이에요.',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.metrics});

  final MemberMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final average = metrics.aiAverage;
    final scores = metrics.scores;
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberHeader(
            name: metrics.member.name,
            subtitle: scores.isEmpty ? '아직 평가받은 업무가 없어요' : '업무 ${scores.length}개 평균',
            value: average == null ? '–' : '$average',
            unit: average == null ? null : '점',
          ),
          const SizedBox(height: 12),
          MetricBar(value: (average ?? 0) / 100),
          if (scores.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < scores.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.border),
                    TaskScoreRow(score: scores[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
