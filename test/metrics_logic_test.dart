import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/metrics_logic.dart';

/// 평가지표 계산 규칙 테스트 (logic/metrics_logic.dart). 피그마 16~19 숫자와 같은지 확인한다.
/// 실행: flutter test
void main() {
  final tasks = demoTasks();
  final evaluations = demoEvaluations();
  final members = demoMembers(const []);
  final metrics = {for (final m in allMemberMetrics(members, tasks, evaluations, demoToday)) m.member.uid: m};

  group('마감 준수율 (16, 17)', () {
    test('팀 전체 6 ÷ 7 = 86%', () {
      // 10/21 기준 마감이 지났는데 안 끝낸 업무는 없다
      final team = deadlineRate(tasks, demoToday);
      expect([team.onTime, team.done, team.overdue, team.percent], [6, 7, 0, 86]);
    });

    test('나 100%, B 100%, C 50% (1건 2일 지연)', () {
      expect(metrics['me']!.deadline.percent, 100);
      expect(metrics['b']!.deadline.percent, 100);
      expect(metrics['c']!.deadline.percent, 50);
      final late = lateTasks(tasks, 'c');
      expect(late.single.title, '데이터 전처리');
      expect(lateDays(late.single), 2);
    });

    test('완료한 업무가 없으면 계산하지 않는다', () {
      expect(deadlineRate(const [], demoToday).percent, isNull);
    });

    test('마감이 지났는데 안 끝낸 업무도 미준수로 센다 (C)', () {
      // 10/25 기준: C의 "중간 발표 준비"(10/24 마감)가 아직 안 끝남
      final later = DateTime(2026, 10, 25, 9);
      final c = memberDeadlineRate(tasks, 'c', later);
      expect([c.onTime, c.done, c.overdue, c.percent], [1, 2, 1, 33]);
      expect(c.missed, 2); // 늦게 끝낸 1 + 지연 중 1
      expect(deadlineFormula(c), '기한 내 1 ÷ (완료 2 + 지연 1)');
      final overdue = overdueTasks(tasks, 'c', later);
      expect(overdue.single.title, '중간 발표 준비');
      expect(overdueDays(overdue.single, later), 1);
    });

    test('업무를 안 끝내고 두면 오히려 준수율이 내려간다 (나)', () {
      // 10/24 기준: 나의 10/21·10/22·10/23 마감 업무 3개가 아직 안 끝남
      final later = DateTime(2026, 10, 24, 9);
      final me = memberDeadlineRate(tasks, 'me', later);
      expect([me.onTime, me.done, me.overdue, me.percent], [3, 3, 3, 50]);
    });
  });

  group('AI 평가 점수 (16, 18)', () {
    test('팀 평균 79점 (평가받은 업무 7개)', () {
      final all = taskScores(tasks, evaluations);
      expect(all.length, 7);
      expect(averageScore(all), 79);
    });

    test('나 82, B 81, C 72', () {
      expect(metrics['me']!.aiAverage, 82);
      expect(metrics['b']!.aiAverage, 81);
      expect(metrics['c']!.aiAverage, 72);
    });

    test('다시 평가받은 업무는 최신 점수만 쓰고 차이를 보여 준다 (78, +14)', () {
      final t8 = metrics['b']!.scores.firstWhere((s) => s.task.id == 't8');
      expect(t8.score, 78);
      expect(t8.diff, 14);
    });
  });

  group('종합 점수 (19)', () {
    test('C 61.0, B 90.5, 나 91.0 — 낮은 순', () {
      final sorted = sortLowFirst(metrics.values.toList(), (m) => m.overall);
      expect(sorted.map((m) => m.member.uid).toList(), ['c', 'b', 'me']);
      expect(sorted.map((m) => overallText(m.overall)).toList(), ['61.0', '90.5', '91.0']);
    });

    test('팀 종합 = (86 + 79) ÷ 2 = 82.5', () {
      final team = overallScore(deadlineRate(tasks, demoToday).percent, averageScore(taskScores(tasks, evaluations)));
      expect(team, 82.5);
    });

    test('평가받은 업무가 없으면 마감 준수율만', () {
      expect(overallScore(100, null), 100);
      expect(overallScore(null, 72), 72);
      expect(overallScore(null, null), isNull);
    });
  });
}
