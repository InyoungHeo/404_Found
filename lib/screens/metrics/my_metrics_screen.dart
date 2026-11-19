import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/metrics_logic.dart';
import '../../logic/task_logic.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'metrics_widgets.dart';

/// 16 나의 평가 지표 (피그마 화면 16, 하단 탭: 지표)
///
/// - 위쪽 "평가 기준 v2 ›" → 13 평가 기준 설정
/// - 내 지표: 마감 준수율 카드(→ 17), AI 평가 점수 카드(→ 18, 업무 줄 → 15)
/// - 참고 지표: 팀원별 업무량 (완료 / 전체)
/// - "팀원 종합 점수 계산하기" → 19
class MyMetricsScreen extends StatelessWidget {
  const MyMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TeamStore.tasks,
        TeamStore.members,
        TeamStore.evaluations,
        TeamStore.criteria,
      ]),
      builder: (context, _) {
        final tasks = TeamStore.tasks.value;
        final me = TeamStore.myUid;
        final deadline = memberDeadlineRate(tasks, me);
        final myScores = memberTaskScores(tasks, TeamStore.evaluations.value, me);
        final members = TeamStore.members.value;

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 16, AppSpacing.screenH, 24),
              children: [
                Row(
                  children: [
                    Expanded(child: Text('나의 평가 지표', style: AppTextStyles.title22)),
                    TextButton(
                      // 평가 기준은 팀 전체에 하나라서 업무 id 자리에 예시 id를 넣는다.
                      onPressed: () => context.push(Routes.criteria(Routes.sampleId)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('평가 기준 v${TeamStore.criteria.value.version}',
                              style: AppTextStyles.caption13Medium.copyWith(color: AppColors.secondary)),
                          const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.secondary),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SectionLabel('내 지표'),
                const SizedBox(height: 8),
                _DeadlineCard(deadline: deadline),
                const SizedBox(height: 16),
                _AiScoreCard(scores: myScores),
                const SizedBox(height: AppSpacing.section),
                _SectionLabel('참고 지표'),
                const SizedBox(height: 8),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('팀원별 업무량', style: AppTextStyles.body14Medium)),
                          Text('완료 / 전체',
                              style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final m in members)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Builder(builder: (context) {
                            final w = memberWorkload(tasks, m.uid);
                            return Row(
                              children: [
                                AppAvatar(shortName(m.name)),
                                const SizedBox(width: 10),
                                Expanded(child: MetricBar(value: w.ratio)),
                                SizedBox(
                                  width: 44,
                                  child: Text('${w.done}/${w.total}',
                                      textAlign: TextAlign.right, style: AppTextStyles.body14Medium),
                                ),
                              ],
                            );
                          }),
                        ),
                      const SizedBox(height: 6),
                      Text('업무가 한 사람에게 몰리면 AI가 알려줘요',
                          style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: '팀원 종합 점수 계산하기',
                  icon: Icons.bar_chart_rounded,
                  expand: true,
                  onPressed: () => context.go(Routes.overallScore),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary));
}

/// 내 마감 준수율 카드
class _DeadlineCard extends StatelessWidget {
  const _DeadlineCard({required this.deadline});

  final DeadlineRate deadline;

  @override
  Widget build(BuildContext context) {
    final percent = deadline.percent;
    final late = deadline.late;
    return NavyHeaderCard(
      title: '마감 준수율',
      actionText: '팀원별 보기',
      onAction: () => context.go(Routes.deadlineRate),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(percent == null ? '–' : '$percent%', style: AppTextStyles.display28),
          const SizedBox(height: 10),
          MetricBar(value: (percent ?? 0) / 100, color: AppColors.primary),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                late == 0 ? Icons.check_rounded : Icons.warning_amber_rounded,
                size: 16,
                color: late == 0 ? AppColors.secondary : AppColors.alert,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  percent == null
                      ? '아직 완료한 업무가 없어요'
                      : '기한 내 완료 ${deadline.onTime} ÷ 완료 업무 ${deadline.done} · '
                          '${late == 0 ? '지연 없음' : '지연 $late건'}',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 내 AI 평가 점수 카드 (평균 + 업무별 점수)
class _AiScoreCard extends StatelessWidget {
  const _AiScoreCard({required this.scores});

  final List<TaskScore> scores;

  @override
  Widget build(BuildContext context) {
    final average = averageScore(scores);
    return NavyHeaderCard(
      title: 'AI 평가 점수',
      actionText: '팀원별 보기',
      onAction: () => context.go(Routes.aiScores),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(average == null ? '–' : '$average', style: AppTextStyles.display28),
              const SizedBox(width: 4),
              Text('점', style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 4),
          if (scores.isEmpty)
            Text('아직 AI 평가를 받은 업무가 없어요',
                style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary))
          else
            for (final s in scores) TaskScoreRow(score: s),
        ],
      ),
    );
  }
}
