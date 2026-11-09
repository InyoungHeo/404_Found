/// 일정 계산 규칙 (20 일정, 22 일정 추가, 23 AI 도우미 회의 잡기).
///
/// 업무 쪽 달력 규칙(eventsOn, hasTeamEventOn, memberDotsOn)은 task_logic.dart에 있다.
/// 테스트: test/schedule_logic_test.dart
library;

import '../models/models.dart';
import '../utils/date_utils.dart';

/// 한 달 달력 칸 (일요일부터 시작). 앞뒤 빈 칸은 null.
/// 예: 2026년 10월 1일이 목요일이면 → [null, null, null, null, 1일, 2일, …]
List<DateTime?> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final days = DateTime(month.year, month.month + 1, 0).day;
  final leading = first.weekday % 7; // 일요일 = 0
  final cells = <DateTime?>[
    for (var i = 0; i < leading; i++) null,
    for (var d = 1; d <= days; d++) DateTime(month.year, month.month, d),
  ];
  // 마지막 줄을 7칸으로 채운다
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

/// "10월 21일 수요일"
String formatLongDate(DateTime date) =>
    '${date.month}월 ${date.day}일 ${weekdayKo(date)}요일';

/// "18:00 – 19:00" 또는 "하루 종일"
String formatEventTime(Event e) {
  if (e.allDay) {
    return isSameDay(e.startAt, e.endAt)
        ? '하루 종일'
        : '${formatMonthDayWeekday(e.startAt)} ~ ${formatMonthDayWeekday(e.endAt)} · 하루 종일';
  }
  return '${formatTime(e.startAt)} – ${formatTime(e.endAt)}';
}

/// 그 시간에 개인 일정이 겹치는 팀원 uid들 (22 "이 시간에 팀원 B 일정이 있어요")
/// exceptEventId: 수정 중인 일정 자기 자신은 빼고 본다.
/// exceptOwner: 개인 일정을 추가할 때 내 일정끼리는 겹쳐도 경고하지 않는다.
List<String> conflictOwners(
  DateTime start,
  DateTime end,
  List<Event> events, {
  String? exceptEventId,
  String? exceptOwner,
}) {
  final probe = Event(
    id: '_probe',
    title: '',
    type: EventType.team,
    ownerId: '',
    startAt: start,
    endAt: end,
  );
  return events
      .where((e) =>
          !e.isTeamEvent &&
          e.id != exceptEventId &&
          e.ownerId != exceptOwner &&
          e.overlaps(probe))
      .map((e) => e.ownerId)
      .toSet()
      .toList();
}

/// 그 시간에 아무 일정(팀 일정 + 팀원 개인 일정)도 없는지
bool isEveryoneFree(DateTime start, DateTime end, List<Event> events) {
  final probe = Event(id: '_probe', title: '', type: EventType.team, ownerId: '', startAt: start, endAt: end);
  return !events.any((e) => e.overlaps(probe));
}

/// 회의 시간 후보 찾기 (23 AI 도우미 "다음 주에 다 같이 되는 시간으로 회의 잡아줘")
///
/// ⚠️ 지금은 간단한 규칙이다. TODO(Firebase 연결 후): Gemini가 요청 글을 읽고 찾게 바꿀 수 있다.
///
/// 규칙: 오늘이 있는 주의 "다음 주" 월~일에서
/// - 평일 저녁 19:00 중 모두 비어 있는 첫 날 1개
/// - 주말 오후 14:00 중 모두 비어 있는 첫 날 1개
/// 를 찾는다. (회의 길이 1시간)
List<DateTime> findMeetingSlots(List<Event> events, DateTime today, {Duration length = const Duration(hours: 1)}) {
  final thisMonday = dateOnly(today).subtract(Duration(days: today.weekday - 1));
  final nextWeek = [
    for (var i = 7; i < 14; i++) DateTime(thisMonday.year, thisMonday.month, thisMonday.day + i),
  ];

  DateTime? firstFree(Iterable<DateTime> days, int hour) {
    for (final day in days) {
      final start = DateTime(day.year, day.month, day.day, hour);
      if (isEveryoneFree(start, start.add(length), events)) return start;
    }
    return null;
  }

  final weekday = firstFree(nextWeek.where((d) => d.weekday <= 5), 19);
  final weekend = firstFree(nextWeek.where((d) => d.weekday >= 6), 14);
  return [if (weekday != null) weekday, if (weekend != null) weekend];
}
