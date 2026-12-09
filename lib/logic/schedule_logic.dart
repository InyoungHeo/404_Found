/// 일정 계산 (20 달력, 22 일정 추가, 23 회의 시간 찾기)
library;

import '../models/models.dart';
import '../utils/date_utils.dart';
import 'task_logic.dart';

/// 한 달 달력 칸 (일요일 시작, 앞뒤 빈 칸은 null)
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

/// 그 시간에 개인 일정이 겹치는 팀원 uid 목록 (22 겹침 안내)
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
  return occurrencesBetween(events, start, end)
      .where(
        (e) =>
            !e.isTeamEvent &&
            e.id != exceptEventId &&
            e.ownerId != exceptOwner &&
            e.overlaps(probe),
      )
      .map((e) => e.ownerId)
      .toSet()
      .toList();
}

/// 그 시간에 아무 일정(팀 일정 + 팀원 개인 일정)도 없는지
bool isEveryoneFree(DateTime start, DateTime end, List<Event> events) {
  final probe = Event(
    id: '_probe',
    title: '',
    type: EventType.team,
    ownerId: '',
    startAt: start,
    endAt: end,
  );
  return !occurrencesBetween(events, start, end).any((e) => e.overlaps(probe));
}

/// 회의 시간 후보 찾기 (23). AI 없이 규칙으로 계산한다.
/// 다음 주에서 평일 19→18→20시, 주말 14→11→16시 중 모두 빈 첫 시간.
/// 평일 2개 + 주말 1개, 최대 3개 (1시간)
List<DateTime> findMeetingSlots(
  List<Event> events,
  DateTime today, {
  Duration length = const Duration(hours: 1),
  int maxCount = 3,
}) {
  final thisMonday = dateOnly(today)
      .subtract(Duration(days: today.weekday - 1));
  final nextWeek = [
    for (var i = 7; i < 14; i++)
      DateTime(thisMonday.year, thisMonday.month, thisMonday.day + i),
  ];

  const weekdayHours = [19, 18, 20]; // 평일: 수업 끝난 저녁
  const weekendHours = [14, 11, 16]; // 주말: 오후 → 오전 → 늦은 오후

  // 그날 모두 비어 있는 첫 시간 (없으면 null)
  DateTime? freeSlotOn(DateTime day) {
    final hours = day.weekday <= 5 ? weekdayHours : weekendHours;
    for (final hour in hours) {
      final start = DateTime(day.year, day.month, day.day, hour);
      if (isEveryoneFree(start, start.add(length), events)) return start;
    }
    return null;
  }

  final weekdays = [
    for (final d in nextWeek.where((d) => d.weekday <= 5)) ?freeSlotOn(d),
  ];
  final weekends = [
    for (final d in nextWeek.where((d) => d.weekday >= 6)) ?freeSlotOn(d),
  ];

  // 평일 2개 + 주말 1개를 먼저 고르고, 모자라면 남은 평일로 채운다.
  final picked = [...weekdays.take(maxCount - 1), ...weekends.take(1)];
  for (final slot in weekdays.skip(maxCount - 1)) {
    if (picked.length >= maxCount) break;
    picked.add(slot);
  }
  return picked..sort();
}

/// 07 시간표 칸을 매주 반복 개인 일정으로 바꾼다 (이어진 같은 이름 칸은 하나로 묶음).
List<Event> weeklyCellsToEvents(
  Map<int, String> cells, {
  required String ownerId,
  required DateTime anchorMonday,
  bool isPublic = false,
}) {
  final result = <Event>[];
  for (var day = 0; day < 7; day++) {
    int? from;
    String? label;
    for (var hour = 0; hour <= 24; hour++) {
      final current = hour < 24 ? cells[day * 24 + hour] : null;
      if (from != null && current != label) {
        final date = DateTime(
          anchorMonday.year,
          anchorMonday.month,
          anchorMonday.day + day,
        );
        result.add(
          Event(
            id: 'my-weekly-$day-$from',
            title: label!,
            type: EventType.personal,
            ownerId: ownerId,
            startAt: DateTime(date.year, date.month, date.day, from),
            endAt: DateTime(date.year, date.month, date.day, hour),
            repeat: EventRepeat.weekly,
            isPublic: isPublic,
          ),
        );
        from = null;
        label = null;
      }
      if (current != null && from == null) {
        from = hour;
        label = current;
      }
    }
  }
  return result;
}
