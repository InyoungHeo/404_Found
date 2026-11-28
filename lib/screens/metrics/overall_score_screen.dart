import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../logic/metrics_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'metrics_widgets.dart';

/// 19 팀원별 종합 점수 (피그마 화면 19)
///
/// 16 나의 평가 지표의 "팀원 종합 점수 계산하기"로 들어온다.
/// - 팀 종합 점수 카드 = (팀 마감 준수율 + 팀 AI 평균) ÷ 2
/// - 종합 점수 비교 세로 막대 차트 (낮은 순, 나는 남색 · 팀원은 진청)
/// - 팀원별 종합 점수 카드 (낮은 순): 종합 점수 + 마감 준수율 막대 + AI 평가 점수 막대
/// - 범례, 계산식 안내
class OverallScoreScreen extends StatelessWidget {
  const OverallScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.tasks, TeamStore.members, TeamStore.evaluations]),
      builder: (context, _) {
        final tasks = TeamStore.tasks.value;
        final evaluations = TeamStore.evaluations.value;
        final members = TeamStore.members.value;

        final teamDeadline = deadlineRate(tasks, TeamStore.now).percent;
        final teamAi = averageScore(taskScores(tasks, evaluations));
        final teamOverall = overallScore(teamDeadline, teamAi);

        final metrics = sortLowFirst(
          allMemberMetrics(members, tasks, evaluations, TeamStore.now),
          (m) => m.overall,
        );

        return Scaffold(
          appBar: const AppTopBar(title: '종합 점수'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            children: [
              _TeamCard(
                overall: teamOverall,
                deadline: teamDeadline,
                ai: teamAi,
                memberCount: members.length,
              ),
              const SizedBox(height: AppSpacing.gap),
              _ChartCard(metrics: metrics),
              const SizedBox(height: AppSpacing.section),
              Row(
                children: [
                  Expanded(child: Text('팀원별 종합 점수', style: AppTextStyles.heading16)),
                  Text('낮은 순', style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
                ],
              ),
              const SizedBox(height: 12),
              for (final m in metrics) ...[
                _MemberCard(metrics: m),
                const SizedBox(height: AppSpacing.gap),
              ],
              const Wrap(
                spacing: 14,
                children: [
                  LegendItem(color: AppColors.secondary, label: '마감 준수율'),
                  LegendItem(color: AppColors.plus, label: 'AI 평가 점수'),
                ],
              ),
              const SizedBox(height: 16),
              const AppNotice(
                '종합 점수 = (마감 준수율 + AI 평가 점수) ÷ 2. 팀 상황을 한눈에 보는 참고용이에요. '
                '평가받은 업무가 없으면 마감 준수율만 써요.',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 남색 팀 종합 점수 카드
class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.overall,
    required this.deadline,
    required this.ai,
    required this.memberCount,
  });

  final double? overall;
  final int? deadline;
  final int? ai;
  final int memberCount;

  @override
  Widget build(BuildContext context) {
    final sub = AppTextStyles.caption12.copyWith(color: AppColors.textOnPrimarySub);
    final parts = [
      if (deadline != null) '마감 준수율 $deadline%',
      if (ai != null) 'AI 평가 $ai점',
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('팀 종합 점수',
                      style: AppTextStyles.body14Medium.copyWith(color: AppColors.textOnPrimary)),
                ),
              ),
              Text(overallText(overall), style: AppTextStyles.display28.copyWith(color: AppColors.textOnPrimary)),
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('점', style: sub),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (overall ?? 0) / 100,
              minHeight: 8,
              color: AppColors.white,
              backgroundColor: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  parts.isEmpty ? '아직 계산할 지표가 없어요' : '${parts.join(' · ')}의 평균',
                  style: sub,
                ),
              ),
              Text('팀원 $memberCount명',
                  style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textOnPrimary)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 종합 점수 비교 세로 막대 차트
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.metrics});

  final List<MemberMetrics> metrics;

  /// 막대 영역 높이 (100점 = 이 높이)
  static const double _chartHeight = 150;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('종합 점수 비교', style: AppTextStyles.body14Medium)),
              Text('100점 만점', style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            // 막대 + 위 숫자 자리
            height: _chartHeight + 24,
            child: Stack(
              children: [
                // 가로 눈금선 (0, 50, 100점 높이)
                for (final level in const [0.0, 0.5, 1.0])
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: _chartHeight * level,
                    child: const Divider(height: 1, color: AppColors.border),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final m in metrics)
                      Expanded(
                        child: Semantics(
                          label: '${m.member.name} 종합 점수 ${overallText(m.overall)}점',
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(overallText(m.overall), style: AppTextStyles.caption12Strong),
                              const SizedBox(height: 6),
                              Container(
                                width: 44,
                                height: _chartHeight * ((m.overall ?? 0) / 100).clamp(0, 1),
                                decoration: BoxDecoration(
                                  // 나는 남색, 팀원은 진청
                                  color: m.member.uid == TeamStore.myUid
                                      ? AppColors.primary
                                      : AppColors.secondary,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final m in metrics)
                Expanded(
                  child: Text(
                    m.member.name,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 14,
            children: [
              LegendItem(color: AppColors.primary, label: '나'),
              LegendItem(color: AppColors.secondary, label: '팀원'),
            ],
          ),
        ],
      ),
    );
  }
}

/// 팀원 종합 점수 카드: 종합 점수 + 마감 준수율 막대 + AI 평가 점수 막대
class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.metrics});

  final MemberMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final deadline = metrics.deadline.percent;
    final ai = metrics.aiAverage;
    final subtitle = switch ((deadline, ai)) {
      (null, null) => '아직 계산할 지표가 없어요',
      (_, null) => '마감 준수율만 (평가받은 업무 없음)',
      (null, _) => 'AI 평가 점수만 (완료한 업무 없음)',
      _ => '마감 준수율 + AI 평가 점수 평균',
    };
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberHeader(
            name: metrics.member.name,
            subtitle: subtitle,
            value: overallText(metrics.overall),
            unit: metrics.overall == null ? null : '점',
          ),
          const SizedBox(height: 12),
          _BarRow(label: '마감 준수율', value: deadline, suffix: '%', color: AppColors.secondary),
          const SizedBox(height: 8),
          _BarRow(label: 'AI 평가 점수', value: ai, suffix: '점', color: AppColors.plus),
        ],
      ),
    );
  }
}

/// 이름 / 막대 / 값 한 줄
class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.suffix, required this.color});

  final String label;
  final int? value;
  final String suffix;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 88,
          child: Text(label, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
        ),
        Expanded(child: MetricBar(value: (value ?? 0) / 100, color: color, height: 7)),
        SizedBox(
          width: 48,
          child: Text(
            value == null ? '–' : '$value$suffix',
            textAlign: TextAlign.right,
            style: AppTextStyles.caption12Strong,
          ),
        ),
      ],
    );
  }
}
