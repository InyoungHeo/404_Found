import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../models/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 15 AI 평가 결과 (피그마 화면 15)
///
/// - 남색 머리 카드: 총점(동그라미) / 업무 이름 / 파일·기준 버전·시각 / 지난 버전 대비
/// - 기준별 점수 · 근거: 항목마다 점수 막대와 원문 인용(쪽 번호).
///   근거를 못 찾은 항목은 빨간 "근거 확인 불가", 인용이 원문과 다르면 "근거 확인 필요" 배지.
/// - 이렇게 고치면 점수가 올라가요 (AI 제안)
/// - 하단 "확인" → 이전 화면 (과제물 12-2)
///
/// 총점은 AI가 아니라 코드가 계산한다 (AiEvaluation.totalScore).
class EvaluationResultScreen extends StatelessWidget {
  const EvaluationResultScreen({super.key, required this.taskId, this.version});

  final String taskId;

  /// 볼 과제물 버전 (null이면 가장 최근 평가)
  final int? version;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.evaluations, TeamStore.submissions, TeamStore.tasks]),
      builder: (context, _) {
        final version = this.version;
        final evaluation = version == null
            ? TeamStore.latestEvaluation(taskId)
            : TeamStore.evaluationFor(taskId, version);
        if (evaluation == null) {
          return Scaffold(
            appBar: const AppTopBar(title: 'AI 평가 결과'),
            body: Center(
              child: Text('아직 평가 결과가 없어요',
                  style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary)),
            ),
          );
        }
        return _Result(taskId: taskId, evaluation: evaluation);
      },
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.taskId, required this.evaluation});

  final String taskId;
  final AiEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final task = TeamStore.taskById(taskId);
    final file = TeamStore.submissionsOf(taskId)
        .where((s) => s.version == evaluation.submissionVersion)
        .map((s) => s.fileName)
        .firstOrNull;
    final at = evaluation.createdAt;
    final diff = scoreDiffFromPrevious(TeamStore.evaluationsOf(taskId), evaluation);

    final info = [
      file ?? 'v${evaluation.submissionVersion}',
      '기준 v${evaluation.criteriaVersion}',
      if (at != null) '${at.month}/${at.day} ${formatTime(at)}',
    ].join(' · ');
    final compare = [
      if (diff != null) 'v${evaluation.submissionVersion - 1} 대비 ${signedText(diff)}',
      'AI 추정치',
    ].join(' · ');

    return Scaffold(
      appBar: const AppTopBar(title: 'AI 평가 결과'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 16),
                children: [
                  // 남색 머리 카드
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.white, width: 4),
                          ),
                          child: Text(
                            '${evaluation.totalScore}',
                            style: AppTextStyles.display28.copyWith(color: AppColors.textOnPrimary),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task?.title ?? '업무',
                                style: AppTextStyles.title18.copyWith(color: AppColors.textOnPrimary),
                              ),
                              const SizedBox(height: 4),
                              Text(info,
                                  style: AppTextStyles.caption12.copyWith(color: AppColors.textOnPrimarySub)),
                              const SizedBox(height: 2),
                              Text(compare,
                                  style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textOnPrimary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.section),
                  Text('기준별 점수 · 근거', style: AppTextStyles.heading16),
                  const SizedBox(height: 12),
                  for (final item in evaluation.items) ...[
                    _ItemCard(item: item),
                    const SizedBox(height: 10),
                  ],
                  if (evaluation.suggestions.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    _Suggestions(suggestions: evaluation.suggestions),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 16),
              child: AppButton(label: '확인', expand: true, onPressed: () => context.pop()),
            ),
          ],
        ),
      ),
    );
  }
}

/// 기준 하나: 이름 · 비중 / 9/10 / 막대 / 근거
class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final EvaluationItem item;

  @override
  Widget build(BuildContext context) {
    final low = isLowScore(item.score);
    final barColor = low ? AppColors.alert : AppColors.secondary;
    final evidence = item.evidence;
    final note = item.note;

    // 근거 줄: 인용문 + 쪽 번호 (+ 의견). 인용문이 없으면 빨간 "근거 확인 불가".
    final Widget evidenceLine;
    if (evidence == null) {
      evidenceLine = Text(
        note == null ? '근거 확인 불가' : '근거 확인 불가 · $note',
        style: AppTextStyles.caption12.copyWith(color: AppColors.alert),
      );
    } else {
      final page = item.page == null ? '' : ' p.${item.page}';
      evidenceLine = Text(
        '"$evidence"$page${note == null ? '' : ' · $note'}',
        style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
      );
    }

    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(item.name, style: AppTextStyles.body14Medium),
              const SizedBox(width: 6),
              Text('비중 ${item.weight}%',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary)),
              if (item.needsCheck) ...[
                const SizedBox(width: 6),
                const AppBadge('근거 확인 필요', tone: AppBadgeTone.alert),
              ],
              const Spacer(),
              Text(
                '${scoreText(item.score)}/10',
                style: AppTextStyles.heading16.copyWith(color: low ? AppColors.alert : AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (item.score / 10).clamp(0, 1).toDouble(),
              minHeight: 6,
              color: barColor,
              backgroundColor: AppColors.tint,
            ),
          ),
          const SizedBox(height: 8),
          evidenceLine,
        ],
      ),
    );
  }
}

/// "이렇게 고치면 점수가 올라가요" 박스
class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.suggestions});

  final List<String> suggestions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AiMark(large: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('이렇게 고치면 점수가 올라가요', style: AppTextStyles.body14Medium),
                const SizedBox(height: 4),
                for (var i = 0; i < suggestions.length; i++)
                  Text(
                    '${i + 1}. ${suggestions[i]}',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
