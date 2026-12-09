/// 업무·일정 계산 (진행률, 남은 업무, 마감 표시, 담당자 추천).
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

/// 한 팀원의 남은 업무 수
int remainingCount(List<Task> tasks, String uid) =>
    tasks.where((t) => t.assigneeId == uid && !t.isDone).length;

/// 한 팀원의 남은 업무를 마감이 가까운 순서로
List<Task> remainingTasksOf(List<Task> tasks, String uid) =>
    sortByDue(tasks.where((t) => t.assigneeId == uid && !t.isDone));

/// 마감이 가까운 순서로 정렬
List<Task> sortByDue(Iterable<Task> tasks) =>
    [...tasks]..sort((a, b) => a.dueAt.compareTo(b.dueAt));

// ───────────── 마감 ─────────────

/// 업무 줄 오른쪽 배지 ("10/14 완료", "오늘", "D-3", "지연 2일")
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

/// 일정이 그날 있으면 그날 날짜로 맞춘 일정, 없으면 null (매주 반복 포함)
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

/// start~end 사이의 일정 (매주 반복 일정은 날짜마다 펼침)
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

/// 팀 일정과 겹치는 팀원 개인 일정의 주인 uid 목록
List<String> overlappingOwners(Event teamEvent, List<Event> events) =>
    occurrencesBetween(events, teamEvent.startAt, teamEvent.endAt)
    .where((e) => !e.isTeamEvent && e.overlaps(teamEvent))
    .map((e) => e.ownerId)
    .toSet()
    .toList();

/// 그 팀원이 그날 개인 일정이 있는지 (업무 마감과 겹치는지 볼 때)
bool hasPersonalEventOn(List<Event> events, String uid, DateTime day) =>
    eventsOn(events, day).any((e) => !e.isTeamEvent && e.ownerId == uid);

// ───────────── 담당자 추천 (10) ─────────────

/// 후보 한 명: 이 사람이 맡았을 때 팀 업무가 얼마나 고르게 나뉘는지
class AssigneeCandidate {
  const AssigneeCandidate({
    required this.uid,
    required this.gap,
    required this.loadBefore,
    required this.loadsAfter,
    required this.matchedRoles,
    required this.remaining,
    required this.warnings,
  });

  final String uid;

  /// 이 사람이 맡은 뒤 팀 업무량 차이 (가장 많은 사람 − 가장 적은 사람)
  final int gap;

  /// 이 사람의 지금 업무량 (난이도 합)
  final int loadBefore;

  /// 이 사람이 맡은 뒤 팀원별 업무량 (uid → 난이도 합)
  final Map<String, int> loadsAfter;

  /// 이 업무에 필요한 역할 중 이 사람의 선호 역할과 맞는 것
  final List<String> matchedRoles;

  /// 지금 남은 업무 수
  final int remaining;

  /// 화면에만 보여주는 주의 사항 (예: 마감일에 개인 일정)
  final List<String> warnings;
}

/// 담당자 추천 결과
class AssigneeRecommendation {
  const AssigneeRecommendation({
    required this.uid,
    required this.reasons,
    this.candidates = const [],
    this.neededRoles = const [],
    this.minGap = 0,
  });

  /// 1순위로 추천한 팀원 uid
  final String uid;

  /// 1순위 추천 이유 (예: 업무가 가장 고르게 나뉨, 선호 역할 "데이터 시각화")
  final List<String> reasons;

  /// 추천 순서의 후보 전체 (화면에는 상위 3명)
  final List<AssigneeCandidate> candidates;

  /// 이 업무에 필요하다고 본 역할
  final List<String> neededRoles;

  /// 후보 중 가장 작은 업무량 차이 (= 가장 고르게 나뉘는 경우)
  final int minGap;

  /// 1순위가 업무도 가장 고르게 나뉘는 사람인지
  bool get bestIsEven => candidates.isNotEmpty && candidates.first.gap == minGap;
}

/// 가장 고른 경우보다 이만큼 넘게 차이 나면 "한쪽으로 몰려요"
const unevenGapMargin = 2;

/// 담당자 추천 (Gemini는 역할·난이도만 판단, 담당자는 여기서 고름).
/// 순서: 선호 역할이 많이 맞는 사람 → 업무량 차이가 작은 사람 → 남은 업무가 적은 사람.
/// 업무량 = 맡은 업무(완료 포함) 난이도 합. 차이가 크면 경고만 하고 사람이 고른다.
AssigneeRecommendation? recommendAssignee({
  required String title,
  required String description,
  required DateTime? dueAt,
  required List<TeamMember> members,
  required List<Task> tasks,
  required List<Event> events,
  List<String>? requiredRoles,
  int difficulty = 2,
}) {
  if (members.isEmpty) return null;
  final text = '$title $description';
  final d = difficulty.clamp(1, 3).toInt();

  // 필요한 역할: AI가 고른 것 → 없으면 업무 글에 나오는 선호 역할 단어
  final needed = (requiredRoles != null && requiredRoles.isNotEmpty)
      ? requiredRoles.toSet().toList()
      : {
          for (final m in members)
            for (final role in m.preferredRoles)
              if (_roleMatches(role, text)) role,
        }.toList();

  List<String> matched(TeamMember m) => needed
      .where((n) => m.preferredRoles.any((r) => _sameRole(r, n)))
      .toList();

  // 지금까지 맡은 업무량 (완료 포함 난이도 합)
  final loads = {
    for (final m in members)
      m.uid: tasks
          .where((t) => t.assigneeId == m.uid)
          .fold<int>(0, (s, t) => s + t.difficultyOrDefault),
  };

  final candidates = [
    for (final m in members)
      () {
        final after = {...loads, m.uid: loads[m.uid]! + d};
        final values = after.values;
        final max = values.reduce((a, b) => a > b ? a : b);
        final min = values.reduce((a, b) => a < b ? a : b);
        return AssigneeCandidate(
          uid: m.uid,
          gap: max - min,
          loadBefore: loads[m.uid]!,
          loadsAfter: after,
          matchedRoles: matched(m),
          remaining: remainingCount(tasks, m.uid),
          warnings: [
            if (dueAt != null && hasPersonalEventOn(events, m.uid, dueAt))
              '마감일에 개인 일정이 있어요',
          ],
        );
      }(),
  ];

  // 가장 고르게 나뉘는 경우보다 많이 몰리면 경고를 붙인다
  final minGap = candidates.map((c) => c.gap).reduce((a, b) => a < b ? a : b);
  final checked = [
    for (final c in candidates)
      c.gap - minGap > unevenGapMargin
          ? AssigneeCandidate(
              uid: c.uid,
              gap: c.gap,
              loadBefore: c.loadBefore,
              loadsAfter: c.loadsAfter,
              matchedRoles: c.matchedRoles,
              remaining: c.remaining,
              warnings: ['업무가 한쪽으로 몰려요', ...c.warnings],
            )
          : c,
  ]..sort((a, b) {
      final byRole = b.matchedRoles.length.compareTo(a.matchedRoles.length);
      if (byRole != 0) return byRole;
      final byGap = a.gap.compareTo(b.gap);
      if (byGap != 0) return byGap;
      return a.remaining.compareTo(b.remaining);
    });

  final best = checked.first;
  final reasons = <String>[
    for (final role in best.matchedRoles) '선호 역할 "$role"',
    if (best.gap == minGap) '업무가 가장 고르게 나뉨',
  ];
  return AssigneeRecommendation(
    uid: best.uid,
    reasons: reasons,
    candidates: checked,
    neededRoles: needed,
    minGap: minGap,
  );
}

/// 추천 첫 문장 (10과 23이 같이 씀)
String assigneeHeadline(String name, AssigneeRecommendation r) {
  final best = r.candidates.isEmpty ? null : r.candidates.first;
  final roles = best?.matchedRoles ?? const <String>[];
  final roleText = roles.map((x) => '"$x"').join(', ');
  if (roles.isEmpty) {
    return '선호 역할이 맞는 사람이 없어서, 맡으면 업무가 가장 고르게 나뉘는 $name님을 추천해요.';
  }
  final who = '$name님이';
  final over = (best?.gap ?? r.minGap) - r.minGap;
  if (over == 0) {
    return '$who 선호 역할 $roleText에 맞고, 맡으면 업무도 가장 고르게 나뉘어요.';
  }
  if (over <= unevenGapMargin) {
    return '$who 선호 역할 $roleText에 맞고, 맡아도 업무가 비교적 고르게 나뉘어요.';
  }
  return '$who 선호 역할 $roleText에 맞아요. 다만 업무가 조금 몰릴 수 있어요. 2순위도 확인해 보세요.';
}

// ───────────── 역할 추천 (23) ─────────────

/// 지금 담당자보다 선호 역할이 더 잘 맞는 사람이 있는 업무
class RoleSuggestion {
  const RoleSuggestion({
    required this.task,
    required this.toUid,
    required this.roles,
    required this.makesUneven,
  });

  /// 담당자를 바꾸면 좋은 업무 (지금 담당자는 task.assigneeId)
  final Task task;

  /// 더 잘 맞는 사람
  final String toUid;

  /// 그 사람의 선호 역할 중 이 업무에 맞는 역할
  final List<String> roles;

  /// 넘기면 그 사람에게 업무가 몰리는지 (경고만 하고 추천은 보여준다)
  final bool makesUneven;
}

/// 남은 업무 중 담당자 선호 역할과 안 맞고 다른 팀원과 맞는 업무를 찾는다.
({List<RoleSuggestion> suggestions, int checked}) roleSuggestions(
  List<TeamMember> members,
  List<Task> tasks,
) {
  final remaining = [for (final t in tasks) if (!t.isDone) t];
  final byId = {for (final m in members) m.uid: m};
  final loads = {
    for (final m in members)
      m.uid: remaining
          .where((t) => t.assigneeId == m.uid)
          .fold<int>(0, (s, t) => s + t.difficultyOrDefault),
  };

  bool fits(TeamMember m, List<String> needed) =>
      needed.any((n) => m.preferredRoles.any((p) => _sameRole(p, n)));

  var checked = 0;
  final result = <RoleSuggestion>[];
  for (final t in remaining) {
    final current = byId[t.assigneeId];
    if (current == null) continue;
    final text = '${t.title} ${t.description}';
    final needed = t.requiredRoles.isNotEmpty
        ? t.requiredRoles
        : {
            for (final m in members)
              for (final r in m.preferredRoles)
                if (_roleMatches(r, text)) r,
          }.toList();
    if (needed.isEmpty) continue;
    checked++;
    if (fits(current, needed)) continue; // 지금 담당자도 역할이 맞음

    final candidates = members.where((m) => m.uid != current.uid && fits(m, needed)).toList()
      ..sort((a, b) => loads[a.uid]!.compareTo(loads[b.uid]!));
    if (candidates.isEmpty) continue;
    final to = candidates.first;

    final after = {
      ...loads,
      current.uid: loads[current.uid]! - t.difficultyOrDefault,
      to.uid: loads[to.uid]! + t.difficultyOrDefault,
    };
    final max = after.values.reduce((a, b) => a > b ? a : b);
    final min = after.values.reduce((a, b) => a < b ? a : b);
    result.add(RoleSuggestion(
      task: t,
      toUid: to.uid,
      roles: [
        for (final n in needed)
          if (to.preferredRoles.any((p) => _sameRole(p, n))) n,
      ],
      makesUneven: after[to.uid] == max && max - min > unevenGapMargin,
    ));
  }

  // 몰리지 않는 추천 먼저, 그다음 마감이 가까운 순
  result.sort((a, b) {
    if (a.makesUneven != b.makesUneven) return a.makesUneven ? 1 : -1;
    return a.task.dueAt.compareTo(b.task.dueAt);
  });
  return (suggestions: result, checked: checked);
}

// ───────────── 업무 쏠림 확인 (23) ─────────────

/// 팀 업무 쏠림 확인 결과
class WorkloadBalance {
  const WorkloadBalance({
    required this.loads,
    required this.gap,
    this.heaviest,
    this.moveTask,
    this.moveTo,
    this.gapAfterMove,
  });

  /// 팀원별 남은 업무량 (uid → 남은 업무 난이도 합)
  final Map<String, int> loads;

  /// 업무량이 가장 많은 사람 − 가장 적은 사람
  final int gap;

  /// 업무가 몰린 사람 (고르게 나뉘어 있으면 null)
  final String? heaviest;

  /// 넘기면 가장 고르게 나뉘는 업무 (넘겨도 나아지지 않으면 null)
  final Task? moveTask;

  /// 그 업무를 받을 사람
  final String? moveTo;

  /// 넘긴 뒤의 차이
  final int? gapAfterMove;

  /// 고르게 나뉘어 있는지 (차이가 unevenGapMargin 이하)
  bool get isEven => heaviest == null;
}

/// 남은 업무가 한 사람에게 몰렸는지 보고, 누구에게 넘기면 가장 고르게 되는지 찾는다.
/// 실제로 넘기는 건 사람이 업무 화면에서 한다.
WorkloadBalance workloadBalance(List<TeamMember> members, List<Task> tasks) {
  final remaining = [for (final t in tasks) if (!t.isDone) t];
  final loads = {
    for (final m in members)
      m.uid: remaining
          .where((t) => t.assigneeId == m.uid)
          .fold<int>(0, (s, t) => s + t.difficultyOrDefault),
  };
  if (loads.length < 2) return WorkloadBalance(loads: loads, gap: 0);

  int gapOf(Map<String, int> l) {
    final v = l.values;
    return v.reduce((a, b) => a > b ? a : b) - v.reduce((a, b) => a < b ? a : b);
  }

  final gap = gapOf(loads);
  if (gap <= unevenGapMargin) return WorkloadBalance(loads: loads, gap: gap);

  final heaviest = loads.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  final membersById = {for (final m in members) m.uid: m};

  Task? bestTask;
  String? bestTo;
  int? bestGap;
  var bestRole = false;
  for (final t in remaining.where((t) => t.assigneeId == heaviest)) {
    for (final m in members) {
      if (m.uid == heaviest) continue;
      final after = {
        ...loads,
        heaviest: loads[heaviest]! - t.difficultyOrDefault,
        m.uid: loads[m.uid]! + t.difficultyOrDefault,
      };
      final g = gapOf(after);
      final roleFit = t.requiredRoles.any(
        (r) => membersById[m.uid]!.preferredRoles.any((p) => _sameRole(p, r)),
      );
      final better = bestGap == null ||
          g < bestGap ||
          (g == bestGap && roleFit && !bestRole) ||
          (g == bestGap && roleFit == bestRole && t.dueAt.isAfter(bestTask!.dueAt));
      if (better) {
        bestTask = t;
        bestTo = m.uid;
        bestGap = g;
        bestRole = roleFit;
      }
    }
  }

  // 넘겨도 차이가 줄지 않으면 넘길 업무는 제안하지 않는다
  final helps = bestGap != null && bestGap < gap;
  return WorkloadBalance(
    loads: loads,
    gap: gap,
    heaviest: heaviest,
    moveTask: helps ? bestTask : null,
    moveTo: helps ? bestTo : null,
    gapAfterMove: helps ? bestGap : null,
  );
}

/// 두 역할 이름이 같은지 (띄어쓰기 무시, 가운데점 역할은 나눠서도 봄)
bool _sameRole(String a, String b) {
  String n(String s) => s.replaceAll(RegExp(r'\s+'), '');
  if (n(a) == n(b)) return true;
  return _roleMatches(a, b) || _roleMatches(b, a);
}

/// 선호 역할이 업무 글에 나오는지 (가운데점 역할은 나눠서도 봄)
bool _roleMatches(String role, String text) {
  if (text.contains(role)) return true;
  return role
      .split('·')
      .map((p) => p.trim())
      .any((p) => p.length >= 2 && text.contains(p));
}
