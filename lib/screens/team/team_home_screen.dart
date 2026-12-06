import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../data/temp_store.dart';
import '../../logic/schedule_logic.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../board/board_widgets.dart';

/// 08 팀 홈 (피그마 화면 08, 하단 탭: 홈)
///
/// 위에서부터
/// 1. 팀 이름 · 과목 · 팀원 수 / 알림 종 / 내 아바타
/// 2. 전체 진행률 카드 (완료 업무 ÷ 전체 업무, 최종 마감 D-day)
/// 3. 이번 주 카드 (팀 일정 = 빨간 칸, 개인 일정 = 사람별 색 점, 이번 주 팀 일정 목록)
/// 4. 팀 게시판 최근 글 3개 (→ 27 팀 게시판, 글 누르면 27-2)
/// 5. 담당 업무 (내 남은 업무 중 마감이 가까운 2개)
/// 6. AI 제안 카드 (→ 24 AI 제안 승인)
///
/// 숫자는 모두 TeamStore 데이터로 계산한다 (logic/task_logic.dart).
class TeamHomeScreen extends StatelessWidget {
  const TeamHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // TeamStore의 값(업무·일정 등)이 바뀌면 화면 전체를 다시 그린다.
    return ListenableBuilder(
      listenable: Listenable.merge([TeamStore.all, TempStore.myName]),
      builder: (context, _) {
        final team = TeamStore.team.value;
        final tasks = TeamStore.tasks.value;
        final today = TeamStore.today;
        final suggestion = TeamStore.pendingSuggestion;

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                AppSpacing.section,
              ),
              children: [
                _Header(
                  team: team,
                  memberCount: TeamStore.members.value.length,
                ),
                const SizedBox(height: 12),
                _ProgressCard(
                  progress: teamProgress(tasks),
                  team: team,
                  today: today,
                ),
                const SizedBox(height: 16),
                _WeekCard(today: today),
                const SizedBox(height: AppSpacing.section),
                // 담당 업무 · 팀 게시판은 각각 하나의 블록(카드)으로
                _MyTasksSection(tasks: tasks, today: today),
                const SizedBox(height: AppSpacing.gap),
                _BoardSection(posts: TeamStore.posts.value),
                if (suggestion != null) ...[
                  const SizedBox(height: 20),
                  AiSuggestionCard(
                    text: suggestion.summary,
                    onTap: () => context.push(Routes.aiSuggestion),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 맨 위 줄: 뒤로(팀 목록) / 팀 이름·과목 / 알림 종 / 내 아바타
class _Header extends StatelessWidget {
  const _Header({required this.team, required this.memberCount});

  final Team team;
  final int memberCount;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (team.course != null && team.course!.isNotEmpty) team.course!,
      '팀원 $memberCount명',
    ].join(' · ');
    final myName = TempStore.myName.value;
    final unread = TeamStore.unreadCount;

    return SizedBox(
      height: 64,
      child: Row(
        children: [
          // 팀 목록(03-1)으로 돌아가기. 탭 화면이라 pop이 아니라 go로 바꾼다.
          IconButton(
            onPressed: () => context.go(Routes.teams),
            tooltip: '팀 목록',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.chevron_left_rounded,
              size: 28,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  team.name,
                  style: AppTextStyles.title18,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // 알림 종 + 안 읽은 알림 수
          IconButton(
            onPressed: () => context.push(Routes.notifications),
            tooltip: '알림',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 26,
                  color: AppColors.textPrimary,
                ),
                if (unread > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.alert,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        unread > 9 ? '9+' : '$unread',
                        style: AppTextStyles.micro11.copyWith(
                          color: AppColors.textOnPrimary,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.push(Routes.profile),
            child: AppAvatar(
              myName.isEmpty ? '?' : myName.substring(0, 1),
              size: AppAvatarSize.medium,
            ),
          ),
        ],
      ),
    );
  }
}

/// 남색 진행률 카드: 전체 진행률 44% / 막대 / 업무 16개 중 7개 완료 / 최종 마감 D-51
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.progress,
    required this.team,
    required this.today,
  });

  final Progress progress;
  final Team team;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final sub = AppTextStyles.caption12.copyWith(
      color: AppColors.textOnPrimarySub,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '전체 진행률',
                    style: AppTextStyles.body14Medium.copyWith(
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                ),
              ),
              Text(
                '${progress.percent}%',
                style: AppTextStyles.display28.copyWith(
                  color: AppColors.textOnPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 진행 막대
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 8,
              color: AppColors.white,
              backgroundColor: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '업무 ${progress.total}개 중 ${progress.done}개 완료',
                  style: sub,
                ),
              ),
              if (team.finalDueAt != null)
                Text(
                  '최종 마감 ${dDayLabel(team.finalDueAt!, today: today)}',
                  style: AppTextStyles.caption12Strong.copyWith(
                    color: AppColors.textOnPrimary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 이번 주 카드 (08 · 08-1): 남색 머리 줄 + 월~일 7칸 + 범례 + 고른 날짜의 일정
/// - 날짜를 누르면 그 날이 선택되고, 아래에 그날의 "내 일정 + 팀 일정"이 보인다 (처음엔 오늘)
/// - 남색 머리 줄을 누르면 20 일정 탭이 고른 날짜로 열린다
class _WeekCard extends StatefulWidget {
  const _WeekCard({required this.today});

  final DateTime today;

  @override
  State<_WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends State<_WeekCard> {
  /// 고른 날짜 (처음엔 오늘)
  late DateTime _selected = dateOnly(widget.today);

  /// 아래 목록에 보여 줄 최대 줄 수 (넘으면 "+N개 더")
  static const _maxRows = 3;

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final events = TeamStore.events.value;
    final members = TeamStore.members.value;
    final memberOrder = members.map((m) => m.uid).toList();
    final days = weekOf(today);
    final me = TeamStore.myUid;

    // 고른 날짜의 일정: 팀 일정 + 내 일정만 (다른 팀원 개인 일정은 위 점으로만 보인다)
    // 20 달력과 같은 계산(eventsOn)을 써서 매주 반복 일정도 그 날짜로 펼쳐진다
    final dayEvents = eventsOn(events, _selected)
        .where((e) => e.isTeamEvent || e.ownerId == me)
        .toList();
    final more = dayEvents.length - _maxRows;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 남색 머리 줄 (누르면 20 일정 탭, 고른 날짜로)
          Material(
            color: AppColors.primary,
            child: InkWell(
              onTap: () => context.go(Routes.scheduleOn(_selected)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '이번 주',
                        style: AppTextStyles.body14Medium.copyWith(
                          color: AppColors.textOnPrimary,
                        ),
                      ),
                    ),
                    Text(
                      formatRange(days.first, days.last),
                      style: AppTextStyles.caption12.copyWith(
                        color: AppColors.textOnPrimarySub,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textOnPrimarySub,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 월~일 7칸
                Row(
                  children: [
                    for (final day in days)
                      Expanded(
                        child: _DayCell(
                          day: day,
                          isToday: isSameDay(day, today),
                          isSelected: isSameDay(day, _selected),
                          onTap: () => setState(() => _selected = dateOnly(day)),
                          hasTeamEvent: hasTeamEventOn(events, day),
                          dotColors: [
                            for (final uid in memberDotsOn(
                              events,
                              day,
                              memberOrder,
                            ))
                              _memberColor(TeamStore.memberIndex(uid)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                // 범례: 팀 일정 · 나 · 팀원 B · 팀원 C
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      const _Legend.teamEvent(),
                      for (var i = 0; i < members.length; i++)
                        _Legend.dot(members[i].name, _memberColor(i)),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Divider(height: 1, color: AppColors.border),
                ),
                // 고른 날짜 제목 (예: 10월 22일 (목))
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                  child: Text(
                    '${_selected.month}월 ${_selected.day}일 (${weekdayKo(_selected)})',
                    style: AppTextStyles.body14Medium,
                  ),
                ),
                if (dayEvents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Text(
                      '이 날은 일정이 없어요',
                      style: AppTextStyles.caption13Medium.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  )
                else ...[
                  for (final e in dayEvents.take(_maxRows))
                    e.isTeamEvent
                        ? _TeamEventRow(event: e, today: today)
                        : _MyEventRow(event: e),
                  if (more > 0)
                    // 다 못 보여 준 일정은 20 달력에서
                    TextButton(
                      onPressed: () => context.go(Routes.scheduleOn(_selected)),
                      child: Text(
                        '+$more개 더',
                        style: AppTextStyles.caption13Medium.copyWith(
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 팀원 순서 번호 → 색 (나 남색, 팀원 B 진청, 팀원 C 연파랑, 그 뒤는 반복)
Color _memberColor(int index) =>
    AppColors.members[index % AppColors.members.length];

/// 이번 주 하루 칸: 요일 / 날짜 숫자 / 점
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
    required this.hasTeamEvent,
    required this.dotColors,
  });

  final DateTime day;
  final bool isToday;

  /// 고른 날짜 → 남색 동그라미 (오늘은 위에 "오늘" 글자로 구분)
  final bool isSelected;
  final VoidCallback onTap;

  /// 팀 일정이 있는 날 → 칸 전체 연한 빨강 + 빨간 숫자
  final bool hasTeamEvent;

  /// 개인 일정이 있는 팀원 색 (최대 3개만 보여 준다)
  final List<Color> dotColors;

  @override
  Widget build(BuildContext context) {
    final dayColor = isSelected
        ? AppColors.textOnPrimary
        : (hasTeamEvent ? AppColors.alert : AppColors.textPrimary);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: hasTeamEvent ? AppColors.alertBg : null,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Column(
        children: [
          Text(
            isToday ? '오늘' : weekdayKo(day),
            style: AppTextStyles.caption12.copyWith(
              color: isToday ? AppColors.textPrimary : AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 4),
          // 고른 날짜는 남색 동그라미
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: isSelected
                ? const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  )
                : null,
            child: Text(
              '${day.day}',
              style: AppTextStyles.heading16.copyWith(color: dayColor),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 5,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final c in dotColors.take(3))
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// 범례 한 칸 (빨간 테두리 네모 = 팀 일정, 색 점 = 팀원)
class _Legend extends StatelessWidget {
  const _Legend.teamEvent() : label = '팀 일정', color = null;
  const _Legend.dot(this.label, Color this.color);

  final String label;

  /// null이면 팀 일정 네모, 아니면 점
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (color == null)
          Container(
            width: 14,
            height: 9,
            decoration: BoxDecoration(
              color: AppColors.alertBg,
              border: Border.all(color: AppColors.alert),
              borderRadius: BorderRadius.circular(2),
            ),
          )
        else
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.micro11.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// 내 일정 한 줄: 남색 세로줄 / 제목 / "15:00 – 17:00 · 내 일정" (누르면 21 일정 상세)
class _MyEventRow extends StatelessWidget {
  const _MyEventRow({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push(Routes.eventDetail(event.id)),
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: AppTextStyles.body14Medium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${formatEventTime(event)} · 내 일정',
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
    );
  }
}

/// 이번 주 팀 일정 한 줄: 빨간 세로줄 / 제목 / "오늘 18:00 · 팀 일정" / 겹침 배지
class _TeamEventRow extends StatelessWidget {
  const _TeamEventRow({required this.event, required this.today});

  final Event event;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final when = isSameDay(event.startAt, today)
        ? '오늘'
        : formatMonthDayWeekday(event.startAt);
    // 이 팀 일정과 시간이 겹치는 사람 (나 포함, 나는 "나")
    final overlaps = TeamStore.overlapNames(event);
    // 배지는 좁아서 2명까지 이름, 그 이상은 "나 외 2명"
    final overlapLabel = overlaps.length <= 2
        ? overlaps.join('·')
        : '${overlaps.first} 외 ${overlaps.length - 1}명';

    return InkWell(
      onTap: () => context.push(Routes.eventDetail(event.id)),
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 38,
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
                  Text(
                    event.title,
                    style: AppTextStyles.body14Medium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '$when ${formatTime(event.startAt)} · 팀 일정',
                    style: AppTextStyles.caption12.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (overlaps.isNotEmpty)
              AppBadge('$overlapLabel 일정과 겹침', tone: AppBadgeTone.alert),
          ],
        ),
      ),
    );
  }
}

/// 홈 블록: 흰 카드 안에 "제목 N · 전체 보기 ›" 머리줄 + 줄 목록(줄 사이 구분선)
/// 담당 업무 · 팀 게시판이 같은 모양을 쓴다.
class _HomeBlock extends StatelessWidget {
  const _HomeBlock({
    required this.title,
    required this.count,
    required this.onMore,
    required this.rows,
    required this.emptyText,
  });

  final String title;
  final int count;

  /// "전체 보기 ›"를 눌렀을 때
  final VoidCallback onMore;

  /// 블록 안 줄들 (비어 있으면 emptyText를 보여 준다)
  final List<Widget> rows;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      shadow: false,
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 머리줄: 제목 + 개수 / 전체 보기 ›
          Row(
            children: [
              Expanded(child: Text('$title $count', style: AppTextStyles.heading16)),
              TextButton(
                onPressed: onMore,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: AppColors.textSecondary,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '전체 보기',
                      style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ],
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 8, 12),
              child: Text(
                emptyText,
                style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
              ),
            )
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.border),
              rows[i],
            ],
        ],
      ),
    );
  }
}

/// 홈 블록 안 한 줄 (누르면 상세로)
class _BlockRow extends StatelessWidget {
  const _BlockRow({required this.onTap, required this.children});

  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
        child: Row(children: children),
      ),
    );
  }
}

/// 담당 업무 N / 전체 보기 + 내 남은 업무 2개 (업무 이름 + 마감 배지)
class _MyTasksSection extends StatelessWidget {
  const _MyTasksSection({required this.tasks, required this.today});

  final List<Task> tasks;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final mine = remainingTasksOf(tasks, TeamStore.myUid);
    return _HomeBlock(
      title: '담당 업무',
      count: mine.length,
      // 하단 탭의 "업무" 탭으로 옮긴다.
      onMore: () => context.go(Routes.tasks),
      emptyText: '남은 담당 업무가 없어요',
      rows: [
        for (final task in mine.take(2))
          _BlockRow(
            onTap: () => context.push(Routes.taskDetail(task.id)),
            children: [
              Expanded(
                child: Text(
                  task.title,
                  style: AppTextStyles.body14,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              // 오늘 마감이거나 지난 업무는 빨간 배지
              AppBadge(
                taskDueLabel(task, today),
                tone: DateTime(task.dueAt.year, task.dueAt.month, task.dueAt.day).isAfter(today)
                    ? AppBadgeTone.soft
                    : AppBadgeTone.alert,
              ),
            ],
          ),
      ],
    );
  }
}

/// 팀 게시판 N / 전체 보기 + 최근 글 3개 (말머리 + 제목 + 이슈 상태)
class _BoardSection extends StatelessWidget {
  const _BoardSection({required this.posts});

  /// 팀 게시글 (최신 글이 앞)
  final List<Post> posts;

  @override
  Widget build(BuildContext context) {
    return _HomeBlock(
      title: '팀 게시판',
      count: posts.length,
      // 홈 탭 안의 27 팀 게시판으로 (하단 탭 유지)
      onMore: () => context.go(Routes.board),
      emptyText: '아직 글이 없어요. 이슈나 공지를 올려 보세요',
      rows: [
        for (final post in posts.take(3))
          _BlockRow(
            onTap: () => context.push(Routes.postDetail(post.id)),
            children: [
              // 홈에서는 공지를 연한 배지로 (이슈만 빨강이 눈에 띄게)
              AppBadge(
                postCategoryLabel(post.category),
                tone: post.isIssue ? AppBadgeTone.alert : AppBadgeTone.soft,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  post.title,
                  style: AppTextStyles.body14,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (post.isIssue) ...[
                const SizedBox(width: 8),
                Text(
                  issueStatusLabel(post.status),
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ],
          ),
      ],
    );
  }
}
