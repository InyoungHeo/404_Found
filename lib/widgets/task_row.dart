import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 업무 한 줄 (피그마 Task Row 컴포넌트, 높이 64).
///
/// 왼쪽 동그라미를 누르면 완료 ↔ 할 일로 바뀌고,
/// 줄의 나머지 부분을 누르면 업무 상세로 간다.
///
/// 사용 예:
/// ```dart
/// TaskRow(
///   title: '자료 조사 정리',
///   subtitle: '담당 나 · 과제물 없음',
///   dueLabel: 'D-1',
///   done: task.isDone,
///   onToggle: () => _toggle(task),
///   onTap: () => context.push('/tasks/${task.id}'),
///   canToggle: task.assigneeId == TeamStore.myUid, // 담당자 본인만 완료 체크
/// )
/// ```
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.dueLabel,
    required this.done,
    this.onToggle,
    this.onTap,
    this.canToggle = true,
  });

  final String title;

  /// 예: "담당 나 · 과제물 없음"
  final String subtitle;

  /// 오른쪽 작은 표시. 예: "오늘", "D-1", "되돌리기"
  final String dueLabel;

  /// 완료된 업무인지
  final bool done;

  /// 동그라미 체크를 눌렀을 때
  final VoidCallback? onToggle;

  /// 줄을 눌렀을 때
  final VoidCallback? onTap;

  /// 완료 체크를 할 수 있는 줄인지 (false면 동그라미를 흐리게 — 담당자가 아닌 업무)
  /// 흐려도 누를 수는 있어서, 화면이 onToggle에서 "담당자만 완료할 수 있어요" 안내를 띄운다.
  final bool canToggle;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.button);
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              // 완료 체크 동그라미 (누르는 영역은 넉넉하게 40x40)
              Semantics(
                button: true,
                checked: done,
                label: !canToggle
                    ? '담당자만 완료할 수 있어요'
                    : (done ? '완료 취소' : '완료로 표시'),
                child: InkResponse(
                  onTap: onToggle,
                  radius: 20,
                  child: SizedBox(
                    width: 24,
                    height: 40,
                    child: Center(
                      child: Opacity(
                        opacity: canToggle ? 1 : 0.35,
                        child: _CheckCircle(done: done),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.body14Medium.copyWith(
                        color: done ? AppColors.textTertiary : AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // 설명 줄이 비어 있으면 제목만 보여 준다 (08 팀 홈 담당 업무)
                    if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done ? AppColors.tint : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.badge),
                ),
                child: Text(
                  dueLabel,
                  style: AppTextStyles.caption12Strong.copyWith(
                    color: done ? AppColors.textSecondary : AppColors.secondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 24x24 체크 동그라미: 할 일 = 빈 동그라미, 완료 = 남색 + 체크
class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? AppColors.primary : AppColors.white,
        border: done ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 14, color: AppColors.textOnPrimary)
          : null,
    );
  }
}
