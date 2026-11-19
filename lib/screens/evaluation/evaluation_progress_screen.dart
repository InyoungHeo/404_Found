import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 14 AI 평가 중 (피그마 화면 14)
///
/// 12-1 "AI 평가 받기"를 누르면 바로 이 화면이 나오고 평가가 시작된다 (하단 버튼 없음).
/// - 평가할 파일 / 적용할 기준(→ 13 기준 수정) / 평가 원칙 / 진행 카드(3단계)
/// - 2.5초 뒤 결과가 저장되고 15 AI 평가 결과로 넘어간다. 진행 카드를 누르면 바로 넘어간다.
///
/// ⚠️ 지금은 앱 안에서 예시 점수를 만든다.
/// TODO(Firebase 연결 후): Cloud Function을 호출하고, 결과가 Firestore에 저장되면 15로 넘어간다.
///   앱을 닫아도 서버에서 평가가 계속되고, 끝나면 알림으로 알려 준다.
class EvaluationProgressScreen extends StatefulWidget {
  const EvaluationProgressScreen({super.key, required this.taskId, this.version});

  final String taskId;

  /// 평가할 과제물 버전 (null이면 최신)
  final int? version;

  @override
  State<EvaluationProgressScreen> createState() => _EvaluationProgressScreenState();
}

class _EvaluationProgressScreenState extends State<EvaluationProgressScreen> {
  /// 진행 단계: 0 파일 읽기 → 1 기준별 채점 → 2 근거 정리 → 3 끝
  int _step = 0;
  Timer? _timer;
  bool _finished = false;

  static const _steps = ['파일 읽기', '기준별 채점', '근거 정리'];

  Submission? get _submission {
    final list = TeamStore.submissionsOf(widget.taskId);
    if (list.isEmpty) return null;
    return list.firstWhere((s) => s.version == widget.version, orElse: () => list.last);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// 처음 단계부터 진행을 시작한다. 0.8초마다 한 단계씩 (3단계 ≈ 2.5초)
  void _start() {
    _timer?.cancel();
    if (_step != 0) setState(() => _step = 0);
    _timer = Timer.periodic(const Duration(milliseconds: 830), (_) {
      if (_step >= _steps.length - 1) {
        _finish();
      } else {
        setState(() => _step++);
      }
    });
  }

  /// 기준 수정(13)에 다녀오는 동안은 멈췄다가, 돌아오면 바뀐 기준으로 다시 시작한다.
  Future<void> _editCriteria() async {
    _timer?.cancel();
    await context.push(Routes.criteria(widget.taskId));
    if (mounted && !_finished) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 평가 결과를 저장하고 15 결과 화면으로
  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    _timer?.cancel();

    final submission = _submission;
    if (submission == null) {
      context.pop();
      return;
    }
    // 예시 평가 만들기 (이전 버전 평가를 바탕으로 조금 오른 점수)
    final previous = TeamStore.latestEvaluation(widget.taskId);
    TeamStore.addEvaluation(
      widget.taskId,
      makeSampleEvaluation(
        id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
        criteria: TeamStore.criteria.value,
        submissionVersion: submission.version,
        previous: previous,
        createdAt: TeamStore.now,
      ),
    );
    // 진행 화면을 결과 화면으로 바꾼다 (뒤로 가면 과제물 화면으로)
    context.pushReplacement(Routes.evaluationResult(widget.taskId, version: submission.version));
  }

  @override
  Widget build(BuildContext context) {
    final submission = _submission;
    final criteria = TeamStore.criteria.value;

    return Scaffold(
      appBar: const AppTopBar(title: 'AI 평가 중'),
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
            // 적용할 기준
            AppCard(
              shadow: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('적용할 기준 · v${criteria.version}', style: AppTextStyles.heading16)),
                      TextButton(
                        onPressed: _editCriteria,
                        child: Text('기준 수정',
                            style: AppTextStyles.caption13Medium.copyWith(color: AppColors.secondary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final item in criteria.items) AppBadge('${item.name} ${item.weight}'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '+ 업무 설명·요구사항도 함께 참고해요',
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
            // 진행 카드 (누르면 바로 결과로)
            GestureDetector(
              onTap: _finish,
              child: _ProgressCard(step: _step, steps: _steps),
            ),
          ],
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
          Text('끝나면 알림으로 알려드려요. 앱을 닫아도 괜찮아요.', style: sub),
        ],
      ),
    );
  }
}
