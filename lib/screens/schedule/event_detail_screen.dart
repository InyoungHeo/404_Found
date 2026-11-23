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

/// 21 일정 상세 (피그마 화면 21) — 보기 전용.
///
/// - 위쪽 "수정" → 22에서 고쳐서 저장
/// - 시간 / 장소 / 메모 / 반복 / 만든 사람
/// - 아래 "삭제" 버튼 하나
/// 다른 팀원의 비공개 개인 일정은 "내용 비공개"로 보이고 수정·삭제할 수 없다.
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TeamStore.events,
      builder: (context, _) {
        final event = TeamStore.eventById(eventId);
        if (event == null) {
          return Scaffold(
            appBar: const AppTopBar(title: '일정 상세'),
            body: Center(
              child: Text(
                '일정을 찾을 수 없어요',
                style: AppTextStyles.body14.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          );
        }
        return _Detail(event: event);
      },
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.event});

  final Event event;

  /// 팀 일정이거나 내 일정이면 고칠 수 있다
  bool get _canEdit => event.isTeamEvent || event.ownerId == TeamStore.myUid;

  String get _timeText {
    final s = event.startAt, e = event.endAt;
    if (event.allDay) {
      return isSameDay(s, e)
          ? '${formatMonthDayWeekday(s)} · 하루 종일'
          : '${formatMonthDayWeekday(s)} ~ ${formatMonthDayWeekday(e)} · 하루 종일';
    }
    final end = isSameDay(s, e) ? formatTime(e) : formatMonthDayWeekdayTime(e);
    return '${formatMonthDayWeekdayTime(s)} – $end';
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (sheet) => SafeArea(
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
              Text('일정을 삭제할까요?', style: AppTextStyles.heading16),
              const SizedBox(height: 4),
              Text(
                event.isTeamEvent ? '팀원 모두의 달력에서 사라져요' : '내 달력에서 사라져요',
                style: AppTextStyles.caption13Medium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: '삭제',
                style: AppButtonStyle.danger,
                expand: true,
                onPressed: () => Navigator.of(sheet).pop(true),
              ),
              const SizedBox(height: 8),
              AppButton(
                label: '취소',
                style: AppButtonStyle.tonal,
                expand: true,
                onPressed: () => Navigator.of(sheet).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      // Firestore에서 삭제가 끝난 뒤 상세 화면을 닫는다.
      await TeamStore.deleteEvent(event.id);
      if (!context.mounted) return;
      context.pop();
    } catch (e) {
      debugPrint('일정 삭제 오류: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('일정을 삭제하지 못했어요. 다시 시도해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = TeamStore.myUid;
    final hidden = !event.isTeamEvent && !event.isPublic && event.ownerId != me;
    final muted = AppTextStyles.body14.copyWith(color: AppColors.textTertiary);

    return Scaffold(
      appBar: AppTopBar(
        title: '일정 상세',
        actionText: _canEdit ? '수정' : null,
        onAction: _canEdit
            ? () => context.push(Routes.eventEdit(event.id))
            : null,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  8,
                  AppSpacing.screenH,
                  16,
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: event.isTeamEvent
                        ? const AppBadge('팀 일정', tone: AppBadgeTone.navy)
                        : AppBadge(
                            '${TeamStore.memberName(event.ownerId)} · 개인 일정',
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(event.titleFor(me), style: AppTextStyles.title22),
                  const SizedBox(height: 12),
                  AppCard(
                    shadow: false,
                    child: Column(
                      children: [
                        _Line(
                          icon: Icons.schedule_rounded,
                          child: Text(
                            _timeText,
                            style: AppTextStyles.body14Medium,
                          ),
                        ),
                        if (!hidden) ...[
                          _Line(
                            icon: Icons.place_outlined,
                            child: Text(
                              event.location ?? '장소 없음',
                              style: event.location == null
                                  ? muted
                                  : AppTextStyles.body14,
                            ),
                          ),
                          _Line(
                            icon: Icons.notes_rounded,
                            child: Text(
                              event.memo ?? '메모 없음',
                              style: event.memo == null
                                  ? muted
                                  : AppTextStyles.body14,
                            ),
                          ),
                        ],
                        _Line(
                          icon: Icons.repeat_rounded,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  event.repeat == EventRepeat.weekly
                                      ? '매주 반복'
                                      : '반복 안 함',
                                  style: AppTextStyles.body14,
                                ),
                              ),
                              Text(
                                '만든 사람 ${TeamStore.memberName(event.createdBy ?? event.ownerId)}',
                                style: AppTextStyles.caption12.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_canEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  8,
                  AppSpacing.screenH,
                  16,
                ),
                child: AppButton(
                  label: '삭제',
                  style: AppButtonStyle.danger,
                  expand: true,
                  onPressed: () => _delete(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 아이콘 + 내용 한 줄
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.child});

  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}
