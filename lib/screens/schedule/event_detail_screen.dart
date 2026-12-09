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

/// 21 일정 상세 (피그마 21). 남의 비공개 일정은 "내용 비공개", 07 시간표 일정은 07에서 수정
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

  /// 07 시간표·시험기간에서 만든 일정인지
  bool get _fromSchedule =>
      event.id.startsWith('my-weekly-') || event.id.startsWith('period-');

  /// 수정할 수 있는 일정인지 (07 시간표 일정은 제외)
  bool get _canEdit =>
      !_fromSchedule && (event.isTeamEvent || event.ownerId == TeamStore.myUid);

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
        SnackBar(content: Text(friendlyError('일정을 삭제하지 못했어요.', e))),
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
            // 내 07 시간표·시험기간: 삭제 대신 07로 안내
            if (_fromSchedule && event.ownerId == TeamStore.myUid)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  8,
                  AppSpacing.screenH,
                  16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppNotice('07 내 일정(시간표·시험기간)에서 만든 일정이에요. 바꾸거나 지우려면 내 일정에서 수정해 주세요.'),
                    const SizedBox(height: 8),
                    AppButton(
                      label: '내 일정 수정하러 가기',
                      style: AppButtonStyle.tonal,
                      expand: true,
                      onPressed: () => context.push(Routes.editSchedule),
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
