import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 24 AI 제안 승인 (피그마 화면 24)
///
/// 팀 홈(08)의 AI 제안 카드를 누르면 뒤 화면 위에 남색 막(50%) + 아래 바텀시트로 열린다.
/// - "AI 제안 · 이렇게 바꿀까요?" → 표(업무 / 담당자 / 마감: 지금 → 제안)
/// - 이유 목록
/// - "승인하면 팀원 B에게 알림 · 팀장만 승인"
/// - 취소(뒤로) / 고쳐서 적용(→ 10 업무 수정) / 승인(→ 업무 변경 후 08)
/// 승인은 팀장만 할 수 있다. 팀장이 아니면 승인 버튼이 흐리게 보인다.
class AiSuggestionScreen extends StatelessWidget {
  const AiSuggestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final suggestion = TeamStore.pendingSuggestion;
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // 남색 막: 누르면 닫힘
          Positioned.fill(
            child: GestureDetector(
              onTap: () => context.pop(),
              child: ColoredBox(color: AppColors.primary.withValues(alpha: 0.5)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              ),
              child: SafeArea(
                top: false,
                child: suggestion == null ? const _NoSuggestion() : _Sheet(suggestion: suggestion),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.suggestion});

  final AiSuggestion suggestion;

  void _approve(BuildContext context) {
    TeamStore.approveSuggestion(suggestion.id);
    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    messenger.showSnackBar(const SnackBar(content: Text('AI 제안을 승인했어요 · 업무에 반영됐어요')));
  }

  @override
  Widget build(BuildContext context) {
    final task = TeamStore.taskById(suggestion.taskId);
    final isLeader = TeamStore.iAmLeader;
    final leaderName = TeamStore.memberName(TeamStore.team.value.ownerId);
    // 알림 받을 사람: 담당자가 바뀌면 새 담당자
    final newAssignee = suggestion.changes.where((c) => c.field == 'assigneeId').firstOrNull?.after;

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 10, AppSpacing.screenH, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 손잡이
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const AiMark(),
              const SizedBox(width: 8),
              Text('AI 제안 · 이렇게 바꿀까요?', style: AppTextStyles.title18),
            ],
          ),
          const SizedBox(height: 16),
          // 표: 항목 / 지금 / 제안
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Column(
              children: [
                const _TableRow(label: '항목', before: '지금', after: '제안', header: true),
                _TableRow(label: '업무', before: task?.title ?? '(지워진 업무)', after: '변경 없음', muted: true),
                for (final c in suggestion.changes) _TableRow(label: c.label, before: c.before, after: c.after),
              ],
            ),
          ),
          if (suggestion.reasons.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('이유', style: AppTextStyles.body14Medium),
                  const SizedBox(height: 6),
                  for (final r in suggestion.reasons)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('· $r', style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary)),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            [
              if (newAssignee != null) '승인하면 $newAssignee에게 알림',
              isLeader ? '팀장만 승인' : '팀장($leaderName)만 승인할 수 있어요',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(label: '취소', style: AppButtonStyle.tonal, onPressed: () => context.pop()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: '고쳐서 적용',
                  style: AppButtonStyle.outline,
                  onPressed: task == null
                      ? null
                      : () {
                          // 시트를 닫은 뒤에도 쓸 수 있게 화면 이동 담당자를 먼저 꺼내 둔다
                          final router = GoRouter.of(context);
                          router.pop();
                          router.push(Routes.taskEdit(task.id));
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: '승인',
                  onPressed: isLeader && task != null ? () => _approve(context) : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 표 한 줄
class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.label,
    required this.before,
    required this.after,
    this.header = false,
    this.muted = false,
  });

  final String label;
  final String before;
  final String after;

  /// 맨 윗줄 (항목 / 지금 / 제안)
  final bool header;

  /// 바뀌지 않는 값 (흐리게)
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final base = header
        ? AppTextStyles.caption12Strong.copyWith(color: AppColors.textSecondary)
        : AppTextStyles.caption13Medium;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: header ? AppColors.tint : null,
        border: header ? null : const Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text(label, style: base.copyWith(color: AppColors.textSecondary))),
          Expanded(child: Text(before, style: base)),
          if (!header) const Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              after,
              style: header || muted
                  ? base.copyWith(color: AppColors.textTertiary)
                  : AppTextStyles.body14Medium.copyWith(color: AppColors.secondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// 처리할 제안이 없을 때
class _NoSuggestion extends StatelessWidget {
  const _NoSuggestion();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('지금은 AI 제안이 없어요', style: AppTextStyles.heading16, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          AppButton(label: '닫기', style: AppButtonStyle.tonal, onPressed: () => context.pop()),
        ],
      ),
    );
  }
}
