import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/schedule_logic.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 20 일정 (피그마 화면 20, 하단 탭: 일정)
///
/// 디자인 결정(11/8): "바쁨"을 따로 두지 않고 모두 "일정"이다.
/// - 팀 일정이 있는 날 = 칸 전체 연한 빨강 + 빨간 숫자
/// - 개인·팀원 일정 = 숫자 아래 작은 점 (사람별 색, 최대 3개)
/// - 고른 날짜 = 남색 동그라미
/// 아래에는 고른 날의 일정 목록, 겹침 주의, "AI에게 모두 되는 시간 찾기"(→ 23)
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.date});

  /// 처음 고를 날짜 (없으면 오늘). AI가 회의를 잡은 뒤 그 날짜로 열 때 쓴다.
  final DateTime? date;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selected = dateOnly(widget.date ?? TeamStore.today);
  late DateTime _month = DateTime(_selected.year, _selected.month);

  @override
  void didUpdateWidget(CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 탭이 이미 열려 있는데 다른 날짜로 다시 들어온 경우
    final date = widget.date;
    if (date != null && date != oldWidget.date) {
      // didUpdateWidget 뒤에는 화면이 다시 그려지므로 setState가 필요 없다
      _selected = dateOnly(date);
      _month = DateTime(date.year, date.month);
    }
  }

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.events, TeamStore.members]),
      builder: (context, _) {
        final events = TeamStore.events.value;
        final members = TeamStore.members.value;
        final dayEvents = eventsOn(events, _selected);
        final teamEvents = dayEvents.where((e) => e.isTeamEvent).toList();
        final personal = dayEvents.where((e) => !e.isTeamEvent).toList();
        // 고른 날 팀 일정과 겹치는 사람 (나 포함, 나는 "나") — 08 홈과 같은 규칙
        final overlapNames = {
          for (final t in teamEvents) ...TeamStore.overlapNames(t),
        }.toList();

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                8,
                AppSpacing.screenH,
                24,
              ),
              children: [
                // 헤더: < 10월 > / + 일정
                Row(
                  children: [
                    IconButton(
                      onPressed: () => _moveMonth(-1),
                      tooltip: '이전 달',
                      icon: const Icon(Icons.chevron_left_rounded, size: 28),
                    ),
                    Text('${_month.month}월', style: AppTextStyles.title22),
                    IconButton(
                      onPressed: () => _moveMonth(1),
                      tooltip: '다음 달',
                      icon: const Icon(Icons.chevron_right_rounded, size: 28),
                    ),
                    const Spacer(),
                    AppButton(
                      label: '일정',
                      icon: Icons.add_rounded,
                      style: AppButtonStyle.outline,
                      size: AppButtonSize.small,
                      onPressed: () =>
                          context.push(Routes.eventNewOn(_selected)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _Legend(members: members),
                const SizedBox(height: 12),
                _MonthCard(
                  month: _month,
                  selected: _selected,
                  events: events,
                  memberOrder: members.map((m) => m.uid).toList(),
                  onSelect: (d) => setState(() => _selected = d),
                ),
                const SizedBox(height: AppSpacing.section),
                Text(formatLongDate(_selected), style: AppTextStyles.heading16),
                const SizedBox(height: 12),
                if (dayEvents.isEmpty)
                  AppCard(
                    shadow: false,
                    child: Text(
                      '이날은 일정이 없어요',
                      style: AppTextStyles.body14.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                for (final e in teamEvents) ...[
                  _TeamEventCard(event: e),
                  const SizedBox(height: 10),
                ],
                for (final e in personal) ...[
                  _PersonalEventCard(event: e),
                  const SizedBox(height: 10),
                ],
                if (overlapNames.isNotEmpty) ...[
                  AppNotice(
                    '팀 일정이 ${overlapNames.join(', ')} 일정과 겹쳐요',
                    tone: AppNoticeTone.alert,
                  ),
                  const SizedBox(height: 12),
                ],
                AppButton(
                  label: 'AI에게 모두 되는 시간 찾기',
                  icon: Icons.auto_awesome_outlined,
                  style: AppButtonStyle.tonal,
                  expand: true,
                  onPressed: () => context.go(Routes.aiAsk('meeting')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 범례: 빨간 칸 = 팀 일정, 점 = 나 / 팀원 B / 팀원 C
class _Legend extends StatelessWidget {
  const _Legend({required this.members});

  final List<TeamMember> members;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.micro11.copyWith(
      color: AppColors.textSecondary,
    );
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 9,
              decoration: BoxDecoration(
                color: AppColors.alertBg,
                border: Border.all(color: AppColors.alert),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 5),
            Text('팀 일정', style: style),
          ],
        ),
        for (var i = 0; i < members.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(color: _memberColor(i)),
              const SizedBox(width: 5),
              Text(members[i].name, style: style),
            ],
          ),
      ],
    );
  }
}

/// 팀원 순서 번호 → 색
Color _memberColor(int index) =>
    AppColors.members[index % AppColors.members.length];

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// 한 달 달력 카드 (일요일부터)
class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.month,
    required this.selected,
    required this.events,
    required this.memberOrder,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime selected;
  final List<Event> events;
  final List<String> memberOrder;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final cells = monthGrid(month);
    const weekdays = ['일', '월', '화', '수', '목', '금', '토'];
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Column(
        children: [
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: AppTextStyles.caption12.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < cells.length ~/ 7; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(child: _buildCell(cells[row * 7 + col])),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCell(DateTime? day) {
    if (day == null) return const SizedBox(height: 56);
    final isSelected = isSameDay(day, selected);
    final team = hasTeamEventOn(events, day);
    final dots = memberDotsOn(events, day, memberOrder);
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${day.month}월 ${day.day}일${team ? ', 팀 일정 있음' : ''}',
      child: GestureDetector(
        onTap: () => onSelect(day),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 56,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: team ? AppColors.alertBg : null,
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: isSelected
                    ? const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${day.day}',
                  style: AppTextStyles.body14Medium.copyWith(
                    color: isSelected
                        ? AppColors.textOnPrimary
                        : (team ? AppColors.alert : AppColors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final uid in dots.take(3))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: _Dot(
                          color: _memberColor(memberOrder.indexOf(uid)),
                          size: 5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 팀 일정 카드: 빨간 세로줄 / 제목 / 시간 · 팀 일정 / "팀" 배지 / ›
class _TeamEventCard extends StatelessWidget {
  const _TeamEventCard({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      onTap: () => context.push(Routes.eventDetail(event.id)),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.alert,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, style: AppTextStyles.body14Medium),
                Text(
                  '${formatEventTime(event)} · 팀 일정',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const AppBadge('팀', tone: AppBadgeTone.alert),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textTertiary,
          ),
        ],
      ),
    );
  }
}

/// 개인 일정 카드: 색 점 / 이름 / 시간 · 제목(비공개면 "내용 비공개")
class _PersonalEventCard extends StatelessWidget {
  const _PersonalEventCard({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final mine = event.ownerId == TeamStore.myUid;
    final canOpen = mine || event.isPublic;
    return AppCard(
      shadow: false,
      // 내 일정이나 공개 일정만 상세로 들어갈 수 있다
      onTap: canOpen ? () => context.push(Routes.eventDetail(event.id)) : null,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          _Dot(
            color: _memberColor(TeamStore.memberIndex(event.ownerId)),
            size: 8,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TeamStore.memberName(event.ownerId),
                  style: AppTextStyles.body14Medium,
                ),
                Text(
                  '${formatEventTime(event)} · ${event.titleFor(TeamStore.myUid)}',
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (canOpen)
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textTertiary,
            ),
        ],
      ),
    );
  }
}
