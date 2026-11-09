import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/metrics_logic.dart';

/// 평가지표 계산 규칙 테스트 (logic/metrics_logic.dart). 피그마 16~19 숫자와 같은지 확인한다.
/// 실행: flutter test
void main() {
  final tasks = sampleTasks();
  final evaluations = sampleEvaluations();
  final members = sampleMembers(const []);
  final metrics = {for (final m in allMemberMetrics(members, tasks, evaluations)) m.member.uid: m};

  group('마감 준수율 (16, 17)', () {
    test('팀 전체 6 ÷ 7 = 86%', () {
      final team = deadlineRate(tasks);
      expect([team.onTime, team.done, team.percent], [6, 7, 86]);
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
      expect(deadlineRate(const []).percent, isNull);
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
      final team = overallScore(deadlineRate(tasks).percent, averageScore(taskScores(tasks, evaluations)));
      expect(team, 82.5);
    });

    test('평가받은 업무가 없으면 마감 준수율만', () {
      expect(overallScore(100, null), 100);
      expect(overallScore(null, 72), 72);
      expect(overallScore(null, null), isNull);
    });
  });
}
