import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 26 알림 (피그마 화면 26)
///
/// - "오늘" / "이전"으로 나눠 보여 준다.
/// - 안 읽은 알림은 흰 카드 + 빨간 점. 누르면 읽음이 되고 관련 화면으로 간다.
/// - 위쪽 "모두 읽음"
/// 종류별 아이콘: 마감·AI 평가 = 남색 반짝이, 변경 = 화살표, 피드백 = 말풍선, 지연 = 시계, 기준 = 조절
///
/// TODO(Firebase 연결 후): 알림은 Cloud Function이 마감·변경을 보고 만들어 보낸다 (단계별 리마인드).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TeamStore.notifications,
      builder: (context, _) {
        final all = [...TeamStore.notifications.value]
          ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
        final today = all.where((n) => n.createdAt != null && isSameDay(n.createdAt!, TeamStore.today)).toList();
        final earlier = all.where((n) => !today.contains(n)).toList();

        return Scaffold(
          appBar: AppTopBar(
            title: '알림',
            actionText: '모두 읽음',
            onAction: TeamStore.unreadCount == 0 ? null : TeamStore.markAllRead,
          ),
          body: all.isEmpty
              ? Center(
                  child: Text('아직 받은 알림이 없어요',
                      style: AppTextStyles.body14.copyWith(color: AppColors.textTertiary)),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 24),
                  children: [
                    if (today.isNotEmpty) ...[
                      const _SectionLabel('오늘'),
                      for (final n in today) _NotificationTile(n),
                    ],
                    if (earlier.isNotEmpty) ...[
                      const _SectionLabel('이전'),
                      for (final n in earlier) _NotificationTile(n),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text(text, style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary)),
      );
}

/// 알림 한 줄
class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.notification);

  final AppNotification notification;

  /// 종류별 아이콘과 남색 상자 여부
  (IconData, bool) get _icon => switch (notification.type) {
        NotificationType.deadline => (Icons.auto_awesome_outlined, true),
        NotificationType.evaluation => (Icons.auto_awesome_outlined, true),
        NotificationType.change => (Icons.swap_vert_rounded, false),
        NotificationType.feedback => (Icons.chat_bubble_outline_rounded, false),
        NotificationType.overdue => (Icons.schedule_rounded, false),
        NotificationType.criteria => (Icons.tune_rounded, false),
      };

  void _open(BuildContext context) {
    TeamStore.markRead(notification.id);
    // link가 없는 옛 마감 알림도 taskId가 있으면 그 업무 상세(11)로 간다
    final taskId = notification.taskId;
    final link = notification.link ?? (taskId != null ? Routes.taskDetail(taskId) : null);
    if (link == null) return;
    // 다른 팀 알림이면 그 팀을 먼저 연다 (그래야 업무를 찾을 수 있다)
    final teamId = notification.teamId;
    if (teamId != null && teamId != TeamStore.team.value.id) {
      final other = TempStore.teamById(teamId);
      if (other == null) {
        // 내가 나갔거나 팀장이 삭제한 팀이면 열 수 없다
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('나갔거나 삭제된 팀의 알림이에요')));
        return;
      }
      TeamStore.openTeam(other);
    }
    context.push(link);
  }

  @override
  Widget build(BuildContext context) {
    final (icon, navy) = _icon;
    final unread = !notification.read;
    final content = Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: navy ? AppColors.primary : AppColors.tint,
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Icon(icon, size: 18, color: navy ? AppColors.textOnPrimary : AppColors.secondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notification.title, style: AppTextStyles.body14Medium),
              if (notification.body.isNotEmpty)
                Text(notification.body, style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary)),
            ],
          ),
        ),
        if (unread) ...[
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: AppColors.alert, shape: BoxShape.circle),
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        label: unread ? '안 읽은 알림' : null,
        child: unread
            ? AppCard(shadow: false, onTap: () => _open(context), child: content)
            : InkWell(
                onTap: () => _open(context),
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Padding(padding: const EdgeInsets.all(AppSpacing.card), child: content),
              ),
      ),
    );
  }
}
