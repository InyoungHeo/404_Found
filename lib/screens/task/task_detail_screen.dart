import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 11 업무 상세 (피그마 화면 11)
///
/// - 위쪽 "수정" → 10 업무 수정, "···" → 업무 삭제
/// - 담당자 "변경" → 팀원 고르기 (Firestore에 저장, 팀원 화면에 실시간 반영)
/// - 마감 (요일 · 시각 · D-day), 설명 · 요구사항
/// - 과제물 줄 → 12 과제물
/// 상태 선택 바는 없다 (완료는 09 업무 목록의 동그라미로).
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        TeamStore.tasks,
        TeamStore.members,
        TeamStore.submissions,
      ]),
      builder: (context, _) {
        final task = TeamStore.taskById(taskId);

        if (task == null) {
          return const _NotFound();
        }

        return _Detail(task: task);
      },
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final today = TeamStore.today;
    final assignee = TeamStore.memberName(task.assigneeId);
    final latest = TeamStore.latestSubmission(task.id);
    final labelStyle = AppTextStyles.body14.copyWith(
      color: AppColors.textSecondary,
    );

    return Scaffold(
      appBar: AppTopBar(
        title: '업무 상세',
        actionText: '수정',
        onAction: () => context.push(Routes.taskEdit(task.id)),
        onMore: () => _showMoreMenu(context),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            8,
            AppSpacing.screenH,
            32,
          ),
          children: [
            Row(
              children: [
                Flexible(child: Text(task.title, style: AppTextStyles.title22)),
                if (task.isDone) ...[
                  const SizedBox(width: 8),
                  const AppBadge('완료', tone: AppBadgeTone.navy),
                ],
              ],
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 담당자
                  Row(
                    children: [
                      Expanded(child: Text('담당자', style: labelStyle)),
                      AppAvatar(_short(assignee)),
                      const SizedBox(width: 6),
                      Text(assignee, style: AppTextStyles.body14Medium),
                      const SizedBox(width: 8),
                      AppButton(
                        label: '변경',
                        style: AppButtonStyle.tonal,
                        size: AppButtonSize.small,
                        onPressed: () => _changeAssignee(context),
                      ),
                    ],
                  ),
                  const _Line(),

                  // 마감
                  Row(
                    children: [
                      Expanded(child: Text('마감', style: labelStyle)),
                      Text(
                        formatMonthDayWeekdayTime(task.dueAt),
                        style: AppTextStyles.body14Medium,
                      ),
                      if (!task.isDone) ...[
                        const SizedBox(width: 6),
                        AppBadge(dDayLabel(task.dueAt, today: today)),
                      ],
                    ],
                  ),
                  const _Line(),

                  // 설명
                  Text('설명', style: labelStyle),
                  const SizedBox(height: 6),
                  Text(
                    task.description.isEmpty ? '설명이 없어요' : task.description,
                    style: AppTextStyles.body14.copyWith(
                      color: task.description.isEmpty
                          ? AppColors.textTertiary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '담당자·마감을 바꾸면 팀원에게 알림이 가요',
              style: AppTextStyles.caption12.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 14),
            LinkRow(
              icon: Icons.description_outlined,
              title: '과제물',
              subtitle: latest == null
                  ? '아직 올린 과제물이 없어요'
                  : '${latest.fileName} · 최신',
              onTap: () => context.push(Routes.submission(task.id)),
            ),
          ],
        ),
      ),
    );
  }

  /// 담당자 바꾸기: 아래에서 팀원 목록이 올라온다.
  /// TODO(알림 연결 후): 바뀐 담당자에게 알림 보내기
  Future<void> _changeAssignee(BuildContext context) async {
    final members = TeamStore.members.value;

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            20,
            AppSpacing.screenH,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('담당자 변경', style: AppTextStyles.heading16),
              const SizedBox(height: 8),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AppAvatar(
                    _short(m.name),
                    size: AppAvatarSize.medium,
                  ),
                  title: Text(m.name, style: AppTextStyles.body14Medium),
                  trailing: m.uid == task.assigneeId
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () {
                    Navigator.of(sheetContext).pop(m.uid);
                  },
                ),
            ],
          ),
        ),
      ),
    );

    if (picked == null || picked == task.assigneeId) {
      return;
    }

    try {
      // Firestore에 담당자 변경 저장
      await TeamStore.updateTask(task.copyWith(assigneeId: picked));

      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('담당자를 바꿨어요 · ${TeamStore.memberName(picked)}'),
          ),
        );
    } catch (e) {
      debugPrint('담당자 변경 오류: $e');
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(friendlyError('담당자 변경에 실패했어요.', e))),
        );
    }
  }

  /// ··· 메뉴: 업무 삭제
  Future<void> _showMoreMenu(BuildContext context) async {
    final delete = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            20,
            AppSpacing.screenH,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('업무를 삭제할까요?', style: AppTextStyles.heading16),
              const SizedBox(height: 4),
              Text(
                '삭제하면 과제물과 평가 결과도 함께 지워져요',
                style: AppTextStyles.caption13Medium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: '삭제',
                style: AppButtonStyle.danger,
                expand: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop(true);
                },
              ),
              const SizedBox(height: 8),
              AppButton(
                label: '취소',
                style: AppButtonStyle.tonal,
                expand: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop(false);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (delete != true || !context.mounted) return;

    try {
      // Firestore 삭제가 성공한 뒤 상세 화면을 닫는다.
      await TeamStore.deleteTask(task.id);

      if (!context.mounted) return;

      context.pop();
    } catch (e) {
      debugPrint('업무 삭제 오류: $e');
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(friendlyError('업무 삭제에 실패했어요.', e))),
        );
    }
  }
}

/// '팀원 B' → 'B', '나' → '나' (아바타 글자)
String _short(String name) {
  if (name.startsWith('팀원 ')) {
    return name.substring(3);
  }

  return name.isEmpty ? '?' : name.substring(0, 1);
}

/// 카드 안 구분선
class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: Divider(height: 1, color: AppColors.border),
    );
  }
}

/// 없는 업무 (지워졌거나 주소가 잘못됨)
class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: '업무 상세'),
      body: Center(
        child: Text(
          '업무를 찾을 수 없어요',
          style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary),
        ),
      ),
    );
  }
}
