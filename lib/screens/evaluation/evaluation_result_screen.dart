import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 15 AI 평가 결과 (피그마 화면 15)
///
/// - 남색 머리 카드: 총점(동그라미) / 업무 이름 / 파일·기준 버전·시각 / 지난 버전 대비
/// - 주요 개선 사항: 개선사항마다 한 줄 요약 (최대 3줄)
/// - "상세보기" → 15-1 (수정할 부분 · 문제점 · 개선 방향)
/// - 하단 "확인" → 이전 화면 (과제물 12-2)
///
/// 항목별 점수·근거는 화면에 보여주지 않는다. (지표 16·18·19 계산에 쓰여서 Firestore에는 계속 저장)
/// 총점은 AI가 아니라 코드가 계산한다 (AiEvaluation.totalScore).
class EvaluationResultScreen extends StatelessWidget {
  const EvaluationResultScreen({super.key, required this.taskId, this.version});

  final String taskId;

  /// 볼 과제물 버전 (null이면 가장 최근 평가)
  final int? version;

  @override
  Widget build(BuildContext context) {
    return _EvaluationLoader(
      taskId: taskId,
      version: version,
      builder: (evaluation) => _Result(taskId: taskId, evaluation: evaluation),
    );
  }
}

/// 15-1 AI 평가 상세보기 (피그마 화면 15-1)
///
/// - 남색 머리 카드: 총점 / 업무 이름 / 파일·시각 / "총점 77점 / 100점 · AI 추정치"
/// - 주요 개선사항: 카드마다 "1. 수정할 부분 (쪽)" / 문제점 / 개선 방향
/// - 고칠 것이 없으면 "주요 개선사항: 없음"
class EvaluationDetailScreen extends StatelessWidget {
  const EvaluationDetailScreen({super.key, required this.taskId, this.version});

  final String taskId;

  /// 볼 과제물 버전 (null이면 가장 최근 평가)
  final int? version;

  @override
  Widget build(BuildContext context) {
    return _EvaluationLoader(
      taskId: taskId,
      version: version,
      builder: (evaluation) => _Detail(taskId: taskId, evaluation: evaluation),
    );
  }
}

/// 평가 결과를 찾아서 보여준다 (없으면 "아직 평가 결과가 없어요")
class _EvaluationLoader extends StatelessWidget {
  const _EvaluationLoader({
    required this.taskId,
    required this.version,
    required this.builder,
  });

  final String taskId;
  final int? version;
  final Widget Function(AiEvaluation evaluation) builder;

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
        return builder(evaluation);
      },
    );
  }
}

/// 15 첫 화면
class _Result extends StatelessWidget {
  const _Result({required this.taskId, required this.evaluation});

  final String taskId;
  final AiEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final at = evaluation.createdAt;
    final diff = scoreDiffFromPrevious(TeamStore.evaluationsOf(taskId), evaluation);

    final info = [
      _fileName(taskId, evaluation),
      '기준 v${evaluation.criteriaVersion}',
      if (at != null) '${at.month}/${at.day} ${formatTime(at)}',
    ].join(' · ');
    final compare = [
      if (diff != null) 'v${evaluation.submissionVersion - 1} 대비 ${signedText(diff)}',
      'AI 추정치',
    ].join(' · ');

    // 요약은 최대 3줄 (나머지는 상세보기에서)
    final lines = evaluation.summaryLines.take(3).toList();

    return _Frame(
      children: [
        _ScoreHeader(
          title: TeamStore.taskById(taskId)?.title ?? '업무',
          score: evaluation.totalScore,
          info: info,
          sub: compare,
        ),
        const SizedBox(height: 12),
        Container(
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
                    Text('주요 개선 사항', style: AppTextStyles.body14Medium),
                    const SizedBox(height: 4),
                    if (lines.isEmpty)
                      Text(
                        '주요 개선사항: 없음',
                        style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                      ),
                    for (var i = 0; i < lines.length; i++)
                      Text(
                        '${i + 1}. ${lines[i]}',
                        style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          label: '상세보기',
          style: AppButtonStyle.outline,
          expand: true,
          onPressed: () => context.push(
            Routes.evaluationDetail(taskId, version: evaluation.submissionVersion),
          ),
        ),
      ],
    );
  }
}

/// 15-1 상세보기
class _Detail extends StatelessWidget {
  const _Detail({required this.taskId, required this.evaluation});

  final String taskId;
  final AiEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final at = evaluation.createdAt;
    final info = [
      _fileName(taskId, evaluation),
      if (at != null) '${at.month}/${at.day} ${formatTime(at)}',
    ].join(' · ');
    final list = evaluation.improvementList;

    return _Frame(
      children: [
        _ScoreHeader(
          title: TeamStore.taskById(taskId)?.title ?? '업무',
          score: evaluation.totalScore,
          info: info,
          sub: '총점 ${evaluation.totalScore}점 / 100점 · AI 추정치',
        ),
        const SizedBox(height: AppSpacing.section),
        Text('주요 개선사항', style: AppTextStyles.heading16),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Text(
            '주요 개선사항: 없음',
            style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
          ),
        for (var i = 0; i < list.length; i++) ...[
          _ImprovementCard(number: i + 1, improvement: list[i]),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// 개선사항 카드: 1. 표 2·3 (p.4) / 문제점 / 개선 방향
class _ImprovementCard extends StatelessWidget {
  const _ImprovementCard({required this.number, required this.improvement});

  final int number;
  final EvaluationImprovement improvement;

  @override
  Widget build(BuildContext context) {
    final i = improvement;
    final body = AppTextStyles.caption13Medium.copyWith(
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w400,
    );
    return AppCard(
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$number. ${i.title}', style: AppTextStyles.body14Medium),
          if (i.problem.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('문제점', style: AppTextStyles.caption12Strong.copyWith(color: AppColors.alert)),
            const SizedBox(height: 4),
            Text(i.problem.trim(), style: body),
          ],
          if (i.fix.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('개선 방향', style: AppTextStyles.caption12Strong),
            const SizedBox(height: 4),
            Text(i.fix.trim(), style: body),
          ],
        ],
      ),
    );
  }
}

/// 15·15-1 공통 틀: 위 제목 + 내용 + 아래 "확인"
class _Frame extends StatelessWidget {
  const _Frame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'AI 평가 결과'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 16),
                children: children,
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

/// 남색 머리 카드: 총점 동그라미 / 업무 이름 / 정보 줄 / 굵은 줄
class _ScoreHeader extends StatelessWidget {
  const _ScoreHeader({
    required this.title,
    required this.score,
    required this.info,
    required this.sub,
  });

  final String title;
  final int score;
  final String info;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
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
              '$score',
              style: AppTextStyles.display28.copyWith(color: AppColors.textOnPrimary),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.title18.copyWith(color: AppColors.textOnPrimary)),
                const SizedBox(height: 4),
                Text(info, style: AppTextStyles.caption12.copyWith(color: AppColors.textOnPrimarySub)),
                const SizedBox(height: 2),
                Text(sub, style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textOnPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 평가한 과제물 파일 이름 (없으면 v1 같은 버전)
String _fileName(String taskId, AiEvaluation evaluation) =>
    TeamStore.submissionsOf(taskId)
        .where((s) => s.version == evaluation.submissionVersion)
        .map((s) => s.fileName)
        .firstOrNull ??
    'v${evaluation.submissionVersion}';
