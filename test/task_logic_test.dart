import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/task_logic.dart';
import 'package:teamaplus/models/models.dart';

/// 업무·일정 계산 규칙 테스트 (logic/task_logic.dart).
/// 예시 데이터가 피그마 숫자와 같은지도 함께 확인한다. 실행: flutter test
void main() {
  final tasks = sampleTasks();
  final events = sampleEvents();
  final members = sampleMembers(const []);
  final today = sampleToday; // 2026-10-21 (수)

  group('진행률 · 업무량 (08 팀 홈, 16 지표)', () {
    test('업무 16개 중 7개 완료 → 44%', () {
      final p = teamProgress(tasks);
      expect(p.total, 16);
      expect(p.done, 7);
      expect(p.percent, 44);
    });

    test('업무가 없으면 0%', () {
      expect(teamProgress(const []).percent, 0);
    });

    test('팀원별 완료 / 전체: 나 3/7, B 2/4, C 2/5', () {
      expect([memberWorkload(tasks, 'me').done, memberWorkload(tasks, 'me').total], [3, 7]);
      expect([memberWorkload(tasks, 'b').done, memberWorkload(tasks, 'b').total], [2, 4]);
      expect([memberWorkload(tasks, 'c').done, memberWorkload(tasks, 'c').total], [2, 5]);
    });

    test('남은 업무: 나 4 · B 2 · C 3, 할 일 전체 9', () {
      expect(remainingCount(tasks, 'me'), 4);
      expect(remainingCount(tasks, 'b'), 2);
      expect(remainingCount(tasks, 'c'), 3);
      expect(tasks.where((t) => !t.isDone).length, 9);
    });

    test('기한 안에 끝낸 업무 6 ÷ 완료 7', () {
      final done = tasks.where((t) => t.isDone);
      expect(done.where((t) => t.isOnTime).length, 6);
    });
  });

  group('마감 배지 글자', () {
    Task task(DateTime due) => Task(id: 'x', title: 'x', assigneeId: 'me', dueAt: due);

    test('오늘 / D-n / 지연', () {
      expect(taskDueLabel(task(DateTime(2026, 10, 21, 23, 59)), today), '오늘');
      expect(taskDueLabel(task(DateTime(2026, 10, 26, 23, 59)), today), 'D-5');
      expect(taskDueLabel(task(DateTime(2026, 10, 19)), today), '지연 2일');
    });

    test('완료한 업무는 완료 날짜', () {
      final t = task(DateTime(2026, 10, 14)).copyWith(
        status: TaskStatus.done,
        completedAt: DateTime(2026, 10, 13, 22),
      );
      expect(taskDueLabel(t, today), '10/13 완료');
    });
  });

  group('이번 주 · 일정', () {
    test('10/21이 들어 있는 주는 10/19(월) ~ 10/25(일)', () {
      final week = weekOf(today);
      expect(week.first, DateTime(2026, 10, 19));
      expect(week.last, DateTime(2026, 10, 25));
    });

    test('21일은 팀 일정 날, 22일은 나·B·C 점 3개', () {
      expect(hasTeamEventOn(events, DateTime(2026, 10, 21)), isTrue);
      expect(hasTeamEventOn(events, DateTime(2026, 10, 22)), isFalse);
      expect(memberDotsOn(events, DateTime(2026, 10, 22), ['me', 'b', 'c']), ['me', 'b', 'c']);
      expect(memberDotsOn(events, DateTime(2026, 10, 20), ['me', 'b', 'c']), ['b']);
    });

    test('자료 공유 회의(21일 18시)는 팀원 B 시험기간과 겹친다', () {
      final meeting = events.firstWhere((e) => e.id == 'e-t21');
      expect(overlappingOwners(meeting, events), ['b']);
    });
  });

  group('담당자 추천 (10 AI 추천 받기)', () {
    test('"데이터 시각화" 업무 → 선호 역할이 맞고 업무가 적은 팀원 B', () {
      final r = recommendAssignee(
        title: '데이터 시각화 초안',
        description: '',
        dueAt: null,
        members: members,
        tasks: tasks,
        events: events,
      )!;
      expect(r.uid, 'b');
      expect(r.reasons, contains('선호 역할 "데이터 시각화"'));
      expect(r.reasons, contains('현재 업무가 가장 적고'));
    });

    test('마감날 개인 일정이 있으면 점수가 깎인다', () {
      // 10/20은 팀원 B 시험기간 → 업무가 가장 적은 B 대신 일정이 없는 팀원 C
      final r = recommendAssignee(
        title: '회의록 정리',
        description: '',
        dueAt: DateTime(2026, 10, 20, 23, 59),
        members: members,
        tasks: tasks,
        events: events,
      )!;
      expect(r.uid, 'c');
    });
  });
}
