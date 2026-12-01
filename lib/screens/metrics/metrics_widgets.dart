import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../logic/metrics_logic.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 평가지표 화면(16~19)에서 같이 쓰는 작은 부품들.

/// 얇은 가로 막대 (값 0~1)
class MetricBar extends StatelessWidget {
  const MetricBar({
    super.key,
    required this.value,
    this.color = AppColors.secondary,
    this.height = 8,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color,
        backgroundColor: AppColors.tint,
      ),
    );
  }
}

/// 팀원 머리 줄: 아바타 / 이름 / 설명 / 오른쪽 큰 숫자(+ 단위)
class MemberHeader extends StatelessWidget {
  const MemberHeader({
    super.key,
    required this.name,
    required this.subtitle,
    required this.value,
    this.unit,
    this.valueColor = AppColors.textPrimary,
  });

  final String name;
  final String subtitle;

  /// 오른쪽 큰 숫자 글자 (예: '50%', '72', '61.0')
  final String value;

  /// 숫자 뒤 작은 단위 (예: '점')
  final String? unit;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppAvatar(shortName(name), size: AppAvatarSize.medium),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTextStyles.body14Medium),
              Text(subtitle, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
            ],
          ),
        ),
        Text(value, style: AppTextStyles.title22.copyWith(color: valueColor)),
        if (unit != null) ...[
          const SizedBox(width: 2),
          Text(unit!, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
        ],
      ],
    );
  }
}

/// 업무 점수 한 줄: 업무 이름 / 설명 / 막대 / 점수 / ›  (누르면 15 평가 결과)
class TaskScoreRow extends StatelessWidget {
  const TaskScoreRow({super.key, required this.score});

  final TaskScore score;

  @override
  Widget build(BuildContext context) {
    final e = score.evaluation;
    final diff = score.diff;
    final detail = diff != null
        ? 'v${e.submissionVersion} · v${e.submissionVersion - 1}보다 ${diff >= 0 ? '+' : ''}$diff'
        : 'v${e.submissionVersion} · ${e.improvementList.isEmpty ? '개선점 없음' : '개선점 ${e.improvementList.length}개'}';
    return InkWell(
      onTap: () => context.push(Routes.evaluationResult(score.task.id, version: e.submissionVersion)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(score.task.title, style: AppTextStyles.body14Medium, overflow: TextOverflow.ellipsis),
                  Text(detail, style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: MetricBar(value: score.score / 100, height: 5)),
            SizedBox(
              width: 36,
              child: Text('${score.score}', textAlign: TextAlign.right, style: AppTextStyles.caption12Strong),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// 남색 머리 줄이 있는 카드 (16 "마감 준수율 · 팀원별 보기 ›")
class NavyHeaderCard extends StatelessWidget {
  const NavyHeaderCard({
    super.key,
    required this.title,
    required this.child,
    this.actionText,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? actionText;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onAction,
            child: Container(
              color: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: AppTextStyles.body14Medium.copyWith(color: AppColors.textOnPrimary)),
                  ),
                  if (actionText != null) ...[
                    Text(actionText!, style: AppTextStyles.caption12.copyWith(color: AppColors.textOnPrimarySub)),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textOnPrimarySub),
                  ],
                ],
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(AppSpacing.card), child: child),
        ],
      ),
    );
  }
}

/// 색 네모 + 글자 범례 (19)
class LegendItem extends StatelessWidget {
  const LegendItem({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(label, style: AppTextStyles.micro11.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

/// '팀원 B' → 'B', '나' → '나' (아바타 글자)
String shortName(String name) {
  if (name.isEmpty) return '?';
  return name.startsWith('팀원 ') ? name.substring(3) : name.substring(0, 1);
}
