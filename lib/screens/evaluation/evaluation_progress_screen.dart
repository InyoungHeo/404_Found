import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/gemini_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 14 AI 평가 중 (피그마 화면 14, 6번 개편안 "3 AI 평가 중")
///
/// 12 "AI 평가 받기"에서 과제 유형을 고르면 이 화면이 나오고 평가가 바로 시작된다.
/// - 평가할 파일 / 적용할 기준(과제 유형 + 기본 7개 + 업무 설명) / 평가 원칙 / 진행 카드(3단계)
/// - GeminiService.evaluate로 평가하고, 결과를 저장한 뒤 15 AI 평가 결과로 넘어간다.
/// - 평가 중에는 뒤로 갈 수 없다 (앱 안에서 평가하므로 화면을 나가면 평가가 끊긴다).
/// - 같은 과제물 버전 + 같은 기준 버전으로 이미 평가했으면 AI를 다시 부르지 않고 그 결과를 보여 준다.
///
/// 진행 단계는 실제 진행이 아니라 시간에 맞춰 넘어가는 표시다 (AI는 한 번에 결과를 준다).
class EvaluationProgressScreen extends StatefulWidget {
  const EvaluationProgressScreen({super.key, required this.taskId, this.version});

  final String taskId;

  /// 평가할 과제물 버전 (null이면 최신)
  final int? version;

  @override
  State<EvaluationProgressScreen> createState() => _EvaluationProgressScreenState();
}

class _EvaluationProgressScreenState extends State<EvaluationProgressScreen> {
  /// 진행 단계: 0 파일 읽기 → 1 기준별 채점 → 2 근거 정리
  int _step = 0;
  Timer? _timer;

  /// AI가 평가하는 중인지 (이때는 뒤로 갈 수 없다)
  bool _running = false;

  /// 실패했을 때 보여 줄 문장 (null이면 실패 아님)
  String? _error;

  /// "다시 시도"가 의미 있는 실패인지 (예시 과제물처럼 다시 해도 안 되면 false)
  bool _canRetry = true;

  static const _steps = ['파일 읽기', '기준별 채점', '근거 정리'];

  Submission? get _submission {
    final list = TeamStore.submissionsOf(widget.taskId);
    if (list.isEmpty) return null;
    return list.firstWhere((s) => s.version == widget.version, orElse: () => list.last);
  }

  @override
  void initState() {
    super.initState();
    // 화면이 먼저 그려진 다음 평가를 시작한다
    WidgetsBinding.instance.addPostFrameCallback((_) => _evaluate());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// AI 평가 시작 (처음 + "다시 시도")
  Future<void> _evaluate() async {
    final submission = _submission;
    final task = TeamStore.taskById(widget.taskId);
    if (submission == null || task == null) {
      _fail('평가할 과제물을 찾지 못했어요.', canRetry: false);
      return;
    }

    // 같은 파일 + 같은 기준으로 이미 평가했으면 AI를 다시 부르지 않는다 (같은 결과 + 하루 사용량 절약)
    final criteriaVersion = TeamStore.criteria.value.version;
    final existing = TeamStore.evaluationFor(widget.taskId, submission.version);
    if (existing != null && existing.criteriaVersion == criteriaVersion) {
      _goToResult(submission.version);
      return;
    }

    final bytes = TeamStore.submissionFile(submission.id);
    if (bytes == null) {
      _fail('예시로 들어 있는 과제물이라 실제 파일이 없어요. 과제물을 새로 올린 다음 평가해 주세요.',
          canRetry: false);
      return;
    }
    final taskType = TeamStore.taskTypes[widget.taskId];
    if (taskType == null) {
      _fail('과제 유형을 먼저 골라 주세요.', canRetry: false);
      return;
    }

    setState(() {
      _running = true;
      _error = null;
      _step = 0;
    });
    _startSteps();

    try {
      final result = await GeminiService().evaluate(
        pdfBytes: bytes,
        submissionVersion: submission.version,
        criteriaVersion: criteriaVersion,
        taskType: taskType,
        taskDescription: task.description,
        taskName: task.title,
      );
      if (!mounted) return;
      _timer?.cancel();
      _running = false;
      // 저장할 때 id와 시각을 정한다
      TeamStore.addEvaluation(
        widget.taskId,
        AiEvaluation(
          id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
          submissionVersion: result.submissionVersion,
          criteriaVersion: result.criteriaVersion,
          items: result.items,
          suggestions: result.suggestions,
          createdAt: TeamStore.now,
        ),
      );
      _goToResult(submission.version);
    } on GeminiEvaluationException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('AI 평가 중 문제가 생겼어요. 다시 시도해 주세요.');
    }
  }

  void _fail(String message, {bool canRetry = true}) {
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _running = false;
      _error = message;
      _canRetry = canRetry;
    });
  }

  /// 진행 단계 표시: 8초마다 한 단계씩, 마지막 단계에서는 결과가 올 때까지 기다린다
  void _startSteps() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (_step < _steps.length - 1) setState(() => _step++);
    });
  }

  /// 진행 화면을 결과 화면으로 바꾼다 (뒤로 가면 과제물 화면으로)
  void _goToResult(int version) {
    if (!mounted) return;
    context.pushReplacement(Routes.evaluationResult(widget.taskId, version: version));
  }

  void _askToWait() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('평가가 끝날 때까지 기다려 주세요.')));
  }

  @override
  Widget build(BuildContext context) {
    final submission = _submission;
    final taskType = TeamStore.taskTypes[widget.taskId];
    final description = TeamStore.taskById(widget.taskId)?.description.trim() ?? '';

    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askToWait();
      },
      child: Scaffold(
        appBar: AppTopBar(title: 'AI 평가 중', showBack: !_running),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
            children: [
              // 평가할 파일
              AppCard(
                shadow: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('평가할 파일', style: AppTextStyles.heading16),
                    const SizedBox(height: 12),
                    if (submission == null)
                      Text('올린 과제물이 없어요', style: AppTextStyles.body14)
                    else
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.tint,
                              borderRadius: BorderRadius.circular(AppRadius.small),
                            ),
                            child: Text('PDF',
                                style: AppTextStyles.caption12Strong.copyWith(color: AppColors.secondary)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(submission.fileName, style: AppTextStyles.body14Medium),
                                Text(
                                  [
                                    TeamStore.memberName(submission.uploadedBy),
                                    submission.sizeLabel,
                                    if (submission.pageCount != null) '${submission.pageCount}쪽',
                                  ].join(' · '),
                                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              // 적용할 기준 (6번 개편안: 과제 유형 + 기본 7개 고정 + 업무 설명)
              AppCard(
                shadow: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('적용할 기준', style: AppTextStyles.heading16),
                    if (taskType != null) ...[
                      const SizedBox(height: 8),
                      Text('과제 유형 · $taskType', style: AppTextStyles.body14Medium),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in GeminiService.baseCriteria) AppBadge(c.name),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      description.isEmpty
                          ? '업무 설명·요구사항이 없어서 기본 기준으로만 평가해요'
                          : '+ 업무 설명·요구사항(교수님 강조사항)도 함께 평가해요',
                      style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              // 평가 원칙
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('평가 원칙', style: AppTextStyles.body14Medium),
                    const SizedBox(height: 8),
                    for (final line in const [
                      '파일에 있는 내용만 근거로 삼아요',
                      '근거를 못 찾으면 "확인 불가"로 표시해요',
                      '같은 파일은 다시 평가해도 같은 결과가 나와요',
                      '점수는 AI 추정치, 최종 판단은 팀이 해요',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            const Icon(Icons.check_rounded, size: 16, color: AppColors.secondary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(line,
                                  style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              // 진행 카드 또는 실패 카드
              if (_error != null)
                _ErrorCard(
                  message: _error!,
                  canRetry: _canRetry,
                  onRetry: _evaluate,
                  onBack: () => context.pop(),
                )
              else
                _ProgressCard(step: _step, steps: _steps),
            ],
          ),
        ),
      ),
    );
  }
}

/// 남색 진행 카드: "AI가 읽는 중…" / 2 / 3단계 / 막대 / 단계 이름
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.step, required this.steps});

  final int step;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final sub = AppTextStyles.caption12.copyWith(color: AppColors.textOnPrimarySub);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_outlined, size: 18, color: AppColors.textOnPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('AI가 읽는 중…',
                    style: AppTextStyles.body14Medium.copyWith(color: AppColors.textOnPrimary)),
              ),
              Text('${step + 1} / ${steps.length}단계', style: sub),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            // 막대가 부드럽게 늘어나도록
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (step + 1) / steps.length),
              duration: const Duration(milliseconds: 600),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                color: AppColors.white,
                backgroundColor: AppColors.secondary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < steps.length; i++)
                Text(
                  i < step ? '${steps[i]} ✓' : steps[i],
                  style: AppTextStyles.caption12.copyWith(
                    color: i <= step ? AppColors.textOnPrimary : AppColors.textOnPrimarySub,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text('평가가 끝날 때까지 앱을 닫지 말아 주세요. 보통 1분 정도 걸려요.', style: sub),
        ],
      ),
    );
  }
}

/// 평가 실패 카드: 이유 + "다시 시도" (또는 "과제물 화면으로")
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.canRetry,
    required this.onRetry,
    required this.onBack,
  });

  final String message;
  final bool canRetry;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.alert),
              const SizedBox(width: 8),
              Text('평가하지 못했어요',
                  style: AppTextStyles.body14Medium.copyWith(color: AppColors.alert)),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: AppTextStyles.body14),
          const SizedBox(height: 12),
          canRetry
              ? AppButton(
                  label: '다시 시도',
                  icon: Icons.refresh_rounded,
                  expand: true,
                  onPressed: onRetry,
                )
              : AppButton(
                  label: '과제물 화면으로',
                  expand: true,
                  onPressed: onBack,
                ),
        ],
      ),
    );
  }
}
