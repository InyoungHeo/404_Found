import 'package:flutter/material.dart';

import '../../data/team_store.dart';
import '../../logic/metrics_logic.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'metrics_widgets.dart';

/// 17 팀원별 마감 준수율 (피그마 화면 17)
///
/// - 팀 전체 마감 준수율 (요약 한 줄)
/// - 팀원 카드 (낮은 순): 이름 / 기한 내 N ÷ 완료 N (+ 지연 N) / 퍼센트 / 막대 / 늦은 업무
/// - 계산식 안내
class DeadlineRateScreen extends StatelessWidget {
  const DeadlineRateScreen({super.key});

  /// 이 값보다 낮으면 빨간색으로 보여 준다
  static const _warnBelow = 70;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.tasks, TeamStore.members]),
      builder: (context, _) {
        final tasks = TeamStore.tasks.value;
        final team = deadlineRate(tasks, TeamStore.now);
        final metrics = sortLowFirst(
          allMemberMetrics(TeamStore.members.value, tasks, const {}, TeamStore.now),
          (m) => m.deadline.percent,
        );

        return Scaffold(
          appBar: const AppTopBar(title: '마감 준수율'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            children: [
              // 팀 전체
              AppCard(
                shadow: false,
                color: AppColors.tint,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Text('팀 전체', style: AppTextStyles.body14Medium)),
                    Text(
                      team.percent == null
                          ? '아직 완료한 업무가 없어요'
                          : '${deadlineFormula(team)} = ',
                      style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                    ),
                    if (team.percent != null) Text('${team.percent}%', style: AppTextStyles.heading16),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              for (final m in metrics) ...[
                _MemberCard(metrics: m, warnBelow: _warnBelow),
                const SizedBox(height: AppSpacing.gap),
              ],
              const AppNotice('마감 준수율 = 기한 안에 끝낸 업무 ÷ (완료한 업무 + 마감이 지났는데 아직 안 끝낸 업무). 마감 전인 업무는 포함하지 않아요.'),
            ],
          ),
        );
      },
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.metrics, required this.warnBelow});

  final MemberMetrics metrics;
  final int warnBelow;

  @override
  Widget build(BuildContext context) {
    final d = metrics.deadline;
    final percent = d.percent;
    final warn = percent != null && percent < warnBelow;
    final late = lateTasks(TeamStore.tasks.value, metrics.member.uid);
    final now = TeamStore.now;
    // 마감 지났는데 아직 안 끝낸 업무 (준수율에 미준수로 들어간 것)
    final overdue = overdueTasks(TeamStore.tasks.value, metrics.member.uid, now);

    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberHeader(
            name: metrics.member.name,
            subtitle: percent == null ? '아직 완료한 업무가 없어요' : deadlineFormula(d),
            value: percent == null ? '–' : '$percent%',
            valueColor: warn ? AppColors.alert : AppColors.textPrimary,
          ),
          const SizedBox(height: 12),
          MetricBar(value: (percent ?? 0) / 100, color: warn ? AppColors.alert : AppColors.secondary),
          // 지연 중인 업무 (아직 안 끝냄)
          for (final t in overdue) ...[
            const SizedBox(height: 12),
            _LateBox(
              title: t.title,
              detail: '마감 ${t.dueAt.month}/${t.dueAt.day} · 아직 안 끝냄 · ${overdueDays(t, now)}일 지연 중',
            ),
          ],
          // 늦게 끝낸 업무
          for (final t in late) ...[
            const SizedBox(height: 12),
            _LateBox(
              title: t.title,
              detail: '마감 ${t.dueAt.month}/${t.dueAt.day} → 완료 '
                  '${t.completedAt!.month}/${t.completedAt!.day} · ${lateDays(t)}일 지연',
            ),
          ],
        ],
      ),
    );
  }
}

/// 마감을 못 지킨 업무 한 칸 (빨간 박스): 늦게 끝낸 업무, 지연 중인 업무
class _LateBox extends StatelessWidget {
  const _LateBox({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.alert),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.caption13Medium.copyWith(color: AppColors.alert)),
                Text(detail, style: AppTextStyles.caption12.copyWith(color: AppColors.alert)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
