/// 업무·일정 계산 규칙.
///
/// 화면에 보이는 숫자(진행률 44%, 남은 업무 4개 등)는 모두 여기서 계산한다.
/// 화면 파일에 숫자를 직접 쓰지 않기 위해서다.
/// Firebase를 연결해도 이 파일은 그대로 쓴다. (데이터만 Firestore에서 온다)
/// 테스트: test/task_logic_test.dart
library;

import '../models/models.dart';
import '../utils/date_utils.dart';

// ───────────── 진행률 · 업무량 ─────────────

/// 진행률 결과 (완료 수, 전체 수, 퍼센트)
class Progress {
  const Progress(this.done, this.total);

  final int done;
  final int total;

  /// 0~1 사이 비율 (막대 길이용). 업무가 없으면 0.
  double get ratio => total == 0 ? 0 : done / total;

  /// 반올림한 퍼센트 (예: 7 ÷ 16 = 43.75 → 44)
  int get percent => (ratio * 100).round();
}

/// 팀 전체 진행률 = 완료한 업무 수 ÷ 전체 업무 수 (08 팀 홈)
Progress teamProgress(List<Task> tasks) =>
    Progress(tasks.where((t) => t.isDone).length, tasks.length);

/// 한 팀원의 업무량 (완료 / 전체) — 16 나의 평가 지표 "팀원별 업무량"
Progress memberWorkload(List<Task> tasks, String uid) =>
    teamProgress(tasks.where((t) => t.assigneeId == uid).toList());

/// 한 팀원에게 남은(아직 완료 안 한) 업무 수 — 08 "담당 업무 4", 10 "업무 4개"
int remainingCount(List<Task> tasks, String uid) =>
    tasks.where((t) => t.assigneeId == uid && !t.isDone).length;

/// 한 팀원의 남은 업무를 마감이 가까운 순서로
List<Task> remainingTasksOf(List<Task> tasks, String uid) =>
    sortByDue(tasks.where((t) => t.assigneeId == uid && !t.isDone));

/// 마감이 가까운 순서로 정렬
List<Task> sortByDue(Iterable<Task> tasks) =>
    [...tasks]..sort((a, b) => a.dueAt.compareTo(b.dueAt));

// ───────────── 마감 ─────────────

/// 업무 줄 오른쪽 배지 글자 (09 업무 목록, 08 담당 업무)
/// - 완료: "10/14 완료"
/// - 오늘 마감: "오늘"
/// - 남음: "D-3"
/// - 지남: "지연 2일"
String taskDueLabel(Task task, DateTime today) {
  if (task.isDone) {
    final c = task.completedAt;
    return c == null ? '완료' : '${c.month}/${c.day} 완료';
  }
  final diff = dateOnly(task.dueAt).difference(dateOnly(today)).inDays;
  if (diff == 0) return '오늘';
  if (diff > 0) return 'D-$diff';
  return '지연 ${-diff}일';
}

// ───────────── 일정 · 달력 ─────────────

/// 오늘이 들어 있는 주의 월~일 7일 (08 이번 주)
List<DateTime> weekOf(DateTime today) {
  final monday = dateOnly(today).subtract(Duration(days: today.weekday - 1));
  return List.generate(7, (i) => DateTime(monday.year, monday.month, monday.day + i));
}

/// 일정이 그날 일어나면 그날 날짜에 맞춘 일정을, 아니면 null을 돌려준다.
///
/// - 반복 안 함: 그날에 걸쳐 있으면 그대로 (여러 날에 걸친 시험기간도 포함)
/// - 매주 반복: 처음 날짜와 같은 요일이고 처음 날짜 이후면, 시각은 그대로 두고 날짜만 그날로 옮긴 복사본
///   (예: 10/5(월) 10~12시 수업 → 10/19(월) 10~12시). 복사본도 id는 원래 일정과 같다.
Event? occurrenceOn(Event e, DateTime day) {
  final d = dateOnly(day);
  if (e.repeat == EventRepeat.weekly) {
    final first = dateOnly(e.startAt);
    if (d.isBefore(first) || d.weekday != first.weekday) return null;
    final days = d.difference(first).inDays;
    return days == 0
        ? e
        : e.copyWith(
            startAt: DateTime(e.startAt.year, e.startAt.month, e.startAt.day + days,
                e.startAt.hour, e.startAt.minute),
            endAt: DateTime(e.endAt.year, e.endAt.month, e.endAt.day + days,
                e.endAt.hour, e.endAt.minute),
          );
  }
  final end = d.add(const Duration(days: 1));
  return e.startAt.isBefore(end) && e.endAt.isAfter(d) ? e : null;
}

/// 그날에 걸쳐 있는 일정들 (매주 반복 일정과 여러 날짜에 걸친 시험기간도 포함)
List<Event> eventsOn(List<Event> events, DateTime day) => [
      for (final e in events) ?occurrenceOn(e, day),
    ]..sort((a, b) => a.startAt.compareTo(b.startAt));

/// start~end 사이에 일어나는 일정들 (매주 반복 일정은 그 사이 날짜마다 펼친다).
/// 시간이 겹치는지 볼 때 쓴다. 반복 안 하는 일정은 그대로 넣는다(겹치는지는 부르는 쪽에서 본다).
List<Event> occurrencesBetween(List<Event> events, DateTime start, DateTime end) {
  final result = <Event>[];
  for (final e in events) {
    if (e.repeat != EventRepeat.weekly) {
      result.add(e);
      continue;
    }
    for (var d = dateOnly(start); !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) {
      final o = occurrenceOn(e, d);
      if (o != null) result.add(o);
    }
  }
  return result;
}

/// 그날 팀 일정이 있는지 (달력 빨간 칸)
bool hasTeamEventOn(List<Event> events, DateTime day) =>
    eventsOn(events, day).any((e) => e.isTeamEvent);

/// 그날 개인 일정이 있는 팀원 uid들 (달력 점) — 팀원 순서대로, 중복 없이
List<String> memberDotsOn(List<Event> events, DateTime day, List<String> memberOrder) {
  final owners = eventsOn(events, day)
      .where((e) => !e.isTeamEvent)
      .map((e) => e.ownerId)
      .toSet();
  return memberOrder.where(owners.contains).toList();
}

/// 팀 일정과 시간이 겹치는 팀원 개인 일정의 주인 uid들
/// (08 "B 일정과 겹침", 20 "팀 일정이 팀원 B 일정과 겹쳐요")
List<String> overlappingOwners(Event teamEvent, List<Event> events) =>
    occurrencesBetween(events, teamEvent.startAt, teamEvent.endAt)
    .where((e) => !e.isTeamEvent && e.overlaps(teamEvent))
    .map((e) => e.ownerId)
    .toSet()
    .toList();

/// 그 팀원이 그날 개인 일정이 있는지 (업무 마감과 겹치는지 볼 때)
bool hasPersonalEventOn(List<Event> events, String uid, DateTime day) =>
    eventsOn(events, day).any((e) => !e.isTeamEvent && e.ownerId == uid);

// ───────────── 담당자 추천 (10 새 업무 "AI 추천 받기") ─────────────

/// 담당자 추천 결과
class AssigneeRecommendation {
  const AssigneeRecommendation({required this.uid, required this.reasons});

  /// 추천한 팀원 uid
  final String uid;

  /// 추천 이유 (예: 선호 역할 "데이터 시각화", 현재 업무가 가장 적고 …)
  final List<String> reasons;
}

/// 업무에 맞는 담당자를 추천한다.
///
/// ⚠️ 지금은 간단한 규칙으로 계산한다.
/// TODO(Firebase 연결 후): Cloud Function에서 Gemini에게 물어보는 방식으로 바꾼다.
///
/// 점수 = 선호 역할 일치 × 2 − 남은 업무 수 − (마감날 개인 일정이 있으면 3)
/// - 선호 역할 일치: 업무 이름·설명에 선호 역할 단어가 들어 있으면 1개당 +1
/// - 점수가 같으면 남은 업무가 적은 사람
AssigneeRecommendation? recommendAssignee({
  required String title,
  required String description,
  required DateTime? dueAt,
  required List<TeamMember> members,
  required List<Task> tasks,
  required List<Event> events,
}) {
  if (members.isEmpty) return null;
  final text = '$title $description';

  // 선호 역할 중 업무 글에 나오는 것 (예: '데이터 시각화' → 업무명 '데이터 시각화 초안')
  List<String> matchedRoles(TeamMember m) =>
      m.preferredRoles.where((role) => _roleMatches(role, text)).toList();

  int score(TeamMember m) {
    var s = matchedRoles(m).length * 2 - remainingCount(tasks, m.uid);
    if (dueAt != null && hasPersonalEventOn(events, m.uid, dueAt)) s -= 3;
    return s;
  }

  final sorted = [...members]..sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      return remainingCount(tasks, a.uid).compareTo(remainingCount(tasks, b.uid));
    });
  final best = sorted.first;

  final minRemaining = members
      .map((m) => remainingCount(tasks, m.uid))
      .reduce((a, b) => a < b ? a : b);

  final reasons = <String>[
    for (final role in matchedRoles(best)) '선호 역할 "$role"',
    if (remainingCount(tasks, best.uid) == minRemaining) '현재 업무가 가장 적고',
    if (dueAt != null && !hasPersonalEventOn(events, best.uid, dueAt))
      '${best.name} 일정과 마감이 안 겹침',
  ];
  return AssigneeRecommendation(uid: best.uid, reasons: reasons);
}

/// 선호 역할이 업무 글에 나오는지.
/// '회의록·자료 정리'처럼 가운데점(·)으로 묶인 역할은 '회의록', '자료 정리'로 나눠서도 본다.
bool _roleMatches(String role, String text) {
  if (text.contains(role)) return true;
  return role
      .split('·')
      .map((p) => p.trim())
      .any((p) => p.length >= 2 && text.contains(p));
}
