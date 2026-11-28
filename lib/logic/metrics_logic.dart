/// 평가지표 계산 규칙 (16~19).
///
/// 팀이 가장 중요하게 보는 기능이라, 화면에 보이는 지표는 모두 여기서 계산한다.
/// - 마감 준수율 = 기한 안에 끝낸 업무 ÷ (완료한 업무 + 마감이 지났는데 아직 안 끝낸 업무)
///   (마감 전인 업무는 빼고, 지연 중인 업무는 미준수로 센다)
/// - AI 평가 점수 = 업무별 "최신" 평가 점수의 평균 (평가 안 받은 업무는 빼고)
/// - 종합 점수 = (마감 준수율 + AI 평가 점수) ÷ 2, 소수 첫째 자리.
///   평가받은 업무가 없으면 마감 준수율만, 마감 준수율을 셀 업무가 없으면 AI 점수만 쓴다.
/// - 팀 종합 = (팀 마감 준수율 + 팀 AI 평균) ÷ 2 (팀원 종합의 평균과는 다를 수 있다)
/// 테스트: test/metrics_logic_test.dart
library;

import '../models/models.dart';
import '../utils/date_utils.dart';

// ───────────── 마감 준수율 (17) ─────────────

/// 마감 준수율 결과
class DeadlineRate {
  const DeadlineRate(this.onTime, this.done, [this.overdue = 0]);

  /// 기한 안에 끝낸 업무 수
  final int onTime;

  /// 완료한 업무 수
  final int done;

  /// 마감이 지났는데 아직 안 끝낸 업무 수 (미준수로 센다)
  final int overdue;

  /// 늦게 끝낸 업무 수
  int get late => done - onTime;

  /// 마감을 못 지킨 업무 수 = 늦게 끝낸 것 + 지연 중인 것
  int get missed => late + overdue;

  /// 계산에 들어가는 업무 수 = 완료 + 지연 중
  int get counted => done + overdue;

  /// 반올림한 퍼센트. 셀 업무가 없으면 null (아직 계산할 수 없음)
  int? get percent => counted == 0 ? null : (onTime / counted * 100).round();
}

/// 업무 목록의 마감 준수율 (팀 전체)
/// now: 지금 시각 (마감이 지났는지 볼 때 쓴다. 화면에서는 TeamStore.now)
DeadlineRate deadlineRate(Iterable<Task> tasks, DateTime now) {
  final done = tasks.where((t) => t.isDone).toList();
  final overdue = tasks.where((t) => t.isOverdue(now)).length;
  return DeadlineRate(done.where((t) => t.isOnTime).length, done.length, overdue);
}

/// 한 팀원의 마감 준수율
DeadlineRate memberDeadlineRate(List<Task> tasks, String uid, DateTime now) =>
    deadlineRate(tasks.where((t) => t.assigneeId == uid), now);

/// 화면에 보여줄 계산식 (예: 기한 내 3 ÷ 완료 4, 기한 내 3 ÷ (완료 4 + 지연 1))
String deadlineFormula(DeadlineRate d) => d.overdue == 0
    ? '기한 내 ${d.onTime} ÷ 완료 ${d.done}'
    : '기한 내 ${d.onTime} ÷ (완료 ${d.done} + 지연 ${d.overdue})';

/// 마감이 지났는데 아직 안 끝낸 업무 목록 (17 빨간 박스, 마감이 오래된 순)
List<Task> overdueTasks(List<Task> tasks, String uid, DateTime now) =>
    tasks.where((t) => t.assigneeId == uid && t.isOverdue(now)).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

/// 지연 중인 업무가 마감에서 며칠 지났는지 (최소 1일)
int overdueDays(Task task, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(task.dueAt)).inDays;
  return days < 1 ? 1 : days;
}

/// 늦게 끝낸 업무 목록 (17 빨간 박스)
List<Task> lateTasks(List<Task> tasks, String uid) => tasks
    .where((t) => t.assigneeId == uid && t.isDone && !t.isOnTime)
    .toList();

/// 며칠 늦었는지 (마감일과 완료일의 날짜 차이, 최소 1일)
int lateDays(Task task) {
  final completed = task.completedAt;
  if (completed == null) return 0;
  final days = dateOnly(completed).difference(dateOnly(task.dueAt)).inDays;
  return days < 1 ? 1 : days;
}

// ───────────── AI 평가 점수 (18) ─────────────

/// 업무 하나의 최신 평가
class TaskScore {
  const TaskScore(this.task, this.evaluation, this.previous);

  final Task task;

  /// 그 업무의 가장 최근 평가
  final AiEvaluation evaluation;

  /// 바로 전 평가 (다시 평가받은 적이 없으면 null)
  final AiEvaluation? previous;

  int get score => evaluation.totalScore;

  /// 지난 평가 대비 차이 (예: +14). 처음 평가면 null
  int? get diff => previous == null ? null : score - previous!.totalScore;
}

/// 평가 목록을 오래된 순서로
List<AiEvaluation> _byTime(List<AiEvaluation> list) => [...list]
  ..sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));

/// 업무별 최신 평가 목록 (평가받은 업무만). 지워진 업무의 평가는 빼고 센다.
List<TaskScore> taskScores(List<Task> tasks, Map<String, List<AiEvaluation>> evaluations) {
  final result = <TaskScore>[];
  for (final task in tasks) {
    final list = evaluations[task.id];
    if (list == null || list.isEmpty) continue;
    final sorted = _byTime(list);
    result.add(TaskScore(task, sorted.last, sorted.length > 1 ? sorted[sorted.length - 2] : null));
  }
  return result;
}

/// 한 팀원이 맡은 업무들의 최신 점수 (높은 점수부터)
List<TaskScore> memberTaskScores(
  List<Task> tasks,
  Map<String, List<AiEvaluation>> evaluations,
  String uid,
) =>
    taskScores(tasks.where((t) => t.assigneeId == uid).toList(), evaluations)
      ..sort((a, b) => b.score.compareTo(a.score));

/// 점수 평균 (반올림). 평가받은 업무가 없으면 null
int? averageScore(List<TaskScore> scores) {
  if (scores.isEmpty) return null;
  final sum = scores.fold<int>(0, (s, x) => s + x.score);
  return (sum / scores.length).round();
}

// ───────────── 종합 점수 (19) ─────────────

/// 종합 점수 = (마감 준수율 + AI 평가 점수) ÷ 2, 소수 첫째 자리.
/// 둘 중 하나만 있으면 있는 것만, 둘 다 없으면 null.
double? overallScore(int? deadlinePercent, int? aiScore) {
  if (deadlinePercent == null && aiScore == null) return null;
  if (aiScore == null) return deadlinePercent!.toDouble();
  if (deadlinePercent == null) return aiScore.toDouble();
  return ((deadlinePercent + aiScore) / 2 * 10).round() / 10;
}

/// 팀원 한 명의 지표 묶음 (17·18·19에서 같이 쓴다)
class MemberMetrics {
  const MemberMetrics({
    required this.member,
    required this.deadline,
    required this.scores,
  });

  final TeamMember member;
  final DeadlineRate deadline;

  /// 평가받은 업무들 (높은 점수부터)
  final List<TaskScore> scores;

  int? get aiAverage => averageScore(scores);
  double? get overall => overallScore(deadline.percent, aiAverage);
}

/// 팀원 모두의 지표 (팀원 순서대로)
List<MemberMetrics> allMemberMetrics(
  List<TeamMember> members,
  List<Task> tasks,
  Map<String, List<AiEvaluation>> evaluations,
  DateTime now,
) => [
      for (final m in members)
        MemberMetrics(
          member: m,
          deadline: memberDeadlineRate(tasks, m.uid, now),
          scores: memberTaskScores(tasks, evaluations, m.uid),
        ),
    ];

/// 낮은 순으로 정렬 (값이 없는 사람은 맨 뒤). 같으면 원래 순서 유지.
List<MemberMetrics> sortLowFirst(List<MemberMetrics> list, num? Function(MemberMetrics) value) {
  final indexed = list.asMap().entries.toList()
    ..sort((a, b) {
      final va = value(a.value), vb = value(b.value);
      if (va == null && vb == null) return a.key.compareTo(b.key);
      if (va == null) return 1;
      if (vb == null) return -1;
      final c = va.compareTo(vb);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
  return [for (final e in indexed) e.value];
}

/// 점수 글자: 61.0 → "61.0", null → "–"
String overallText(double? value) => value == null ? '–' : value.toStringAsFixed(1);
