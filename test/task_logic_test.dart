import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/task_logic.dart';
import 'package:teamaplus/models/models.dart';

/// 업무·일정 계산 규칙 테스트 (logic/task_logic.dart).
/// 예시 데이터가 피그마 숫자와 같은지도 함께 확인한다. 실행: flutter test
void main() {
  final tasks = demoTasks();
  final events = demoEvents();
  final members = demoMembers(const []);
  final today = demoToday; // 2026-10-21 (수)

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

  group('담당자 추천 (10 AI 추천 받기) — 역할 맞는 사람 중 업무가 가장 고르게 나뉘는 사람', () {
    // 예시 업무는 난이도가 없어서 모두 보통(2)으로 계산
    // 지금까지 맡은 업무량: 나 7개×2=14, B 4개×2=8, C 5개×2=10
    test('보통 업무 → B가 맡으면 업무량 차이가 4로 가장 작다', () {
      final r = recommendAssignee(
        title: '데이터 시각화 초안',
        description: '',
        dueAt: null,
        members: members,
        tasks: tasks,
        events: events,
      )!;
      // B: [14, 10, 10] → 4 / C: [14, 8, 12] → 6 / 나: [16, 8, 10] → 8
      expect(r.uid, 'b');
      expect(r.candidates.map((c) => c.gap).toList(), [4, 6, 8]);
      expect(r.reasons, contains('업무가 가장 고르게 나뉨'));
      expect(r.reasons, contains('선호 역할 "데이터 시각화"'));
    });

    test('AI가 고른 역할(requiredRoles)이 있으면 업무 글에 단어가 없어도 맞춘다', () {
      final r = recommendAssignee(
        title: '설문 결과 그래프 만들기',
        description: '',
        dueAt: null,
        members: members,
        tasks: tasks,
        events: events,
        requiredRoles: ['데이터 시각화'],
      )!;
      expect(r.candidates.first.matchedRoles, ['데이터 시각화']);
    });

    test('어려운 업무는 업무량이 가장 적어지는 쪽으로 간다', () {
      // B의 남은 업무만 어려움(3), 나머지는 쉬움(1)
      // 업무량: 나 7, B 2×3+2×1=8, C 5
      final mixed = [
        for (final t in tasks)
          t.assigneeId == 'b' && !t.isDone
              ? t.copyWith(difficulty: 3)
              : t.copyWith(difficulty: 1),
      ];
      final r = recommendAssignee(
        title: '최종 보고서 본문 작성',
        description: '',
        dueAt: null,
        members: members,
        tasks: mixed,
        events: events,
        requiredRoles: ['아무도 없는 역할'], // 역할이 맞는 사람이 없으면 고르게 나뉘는 기준만 본다
        difficulty: 3,
      )!;
      // C: [7, 8, 8] → 1 / 나: [10, 8, 5] → 5 / B: [7, 11, 5] → 6
      expect(r.uid, 'c');
      expect(r.candidates.first.gap, 1);
    });

    test('마감날 개인 일정은 순서를 바꾸지 않고 경고로만 보여준다', () {
      // 10/20은 팀원 B 시험기간
      final r = recommendAssignee(
        title: '회의록 정리',
        description: '',
        dueAt: DateTime(2026, 10, 20, 23, 59),
        members: members,
        tasks: tasks,
        events: events,
      )!;
      final b = r.candidates.firstWhere((c) => c.uid == 'b');
      expect(b.warnings, contains('마감일에 개인 일정이 있어요'));
    });

    test('선호 역할이 맞으면 업무가 조금 몰려도 1순위, 대신 경고를 붙인다', () {
      // 업무량: 나 7, B 8, C 5 (B의 남은 업무만 어려움)
      final mixed = [
        for (final t in tasks)
          t.assigneeId == 'b' && !t.isDone
              ? t.copyWith(difficulty: 3)
              : t.copyWith(difficulty: 1),
      ];
      final r = recommendAssignee(
        title: '설문 결과 그래프 만들기',
        description: '',
        dueAt: null,
        members: members,
        tasks: mixed,
        events: events,
        requiredRoles: ['데이터 시각화'],
        difficulty: 2,
      )!;
      // B: [7, 10, 5] → 5 / C: [7, 8, 7] → 1 / 나: [9, 8, 5] → 4
      expect(r.uid, 'b');
      expect(r.minGap, 1);
      expect(r.bestIsEven, isFalse);
      expect(r.candidates.first.warnings, contains('업무가 한쪽으로 몰려요'));
      expect(r.candidates[1].uid, 'c'); // 다음은 가장 고르게 나뉘는 C
    });

    test('추천 첫 문장: 역할이 맞고 가장 고르게 나뉨', () {
      final r = recommendAssignee(
        title: '데이터 시각화 초안',
        description: '',
        dueAt: null,
        members: members,
        tasks: tasks,
        events: events,
      )!;
      expect(
        assigneeHeadline('비', r),
        '비님이 선호 역할 "데이터 시각화"에 맞고, 맡으면 업무도 가장 고르게 나뉘어요.',
      );
    });

    test('추천 첫 문장: 역할이 맞는 사람이 없으면 고르게 나뉘는 사람', () {
      final r = recommendAssignee(
        title: '최종 보고서 본문 작성',
        description: '',
        dueAt: null,
        members: members,
        tasks: tasks,
        events: events,
        requiredRoles: ['아무도 없는 역할'],
      )!;
      expect(assigneeHeadline('비', r), startsWith('선호 역할이 맞는 사람이 없어서'));
    });
  });

  group('업무 쏠림 확인 (23 AI 도우미 "역할 추천")', () {
    test('나에게 몰렸으면 마감이 가장 늦은 업무를 B에게 넘기라고 한다', () {
      // 남은 업무량(보통 2): 나 4개×2=8, B 2개×2=4, C 3개×2=6 → 차이 4
      final b = workloadBalance(members, tasks);
      expect(b.loads, {'me': 8, 'b': 4, 'c': 6});
      expect(b.isEven, isFalse);
      expect(b.heaviest, 'me');
      // "발표 대본 작성"(10/30)을 B에게 → 나 6, B 6, C 6 → 차이 0
      expect(b.moveTask!.id, 't4');
      expect(b.moveTo, 'b');
      expect(b.gapAfterMove, 0);
    });

    test('차이가 2 이하면 고르게 나뉜 것으로 본다', () {
      // 나의 남은 업무만 쉬움(1) → 나 4, B 4, C 6 → 차이 2
      final easy = [
        for (final t in tasks)
          t.assigneeId == 'me' ? t.copyWith(difficulty: 1) : t,
      ];
      final b = workloadBalance(members, easy);
      expect(b.gap, 2);
      expect(b.isEven, isTrue);
      expect(b.moveTask, isNull);
    });
  });

  group('역할 추천 (23 AI 도우미 "역할 추천")', () {
    test('담당자보다 선호 역할이 더 맞는 팀원이 있는 업무를 찾는다', () {
      // 나: 자료 검색·수집, 보고서 작성 / B: 데이터 시각화, 데이터 수집·정제 / C: PPT 제작, 발표
      final r = roleSuggestions(members, tasks);
      // 역할을 알 수 있는 남은 업무: 데이터 시각화 초안, 발표 대본 작성, 중간 발표 준비, 발표 자료 디자인
      expect(r.checked, 4);
      expect(r.suggestions.map((s) => s.task.id).toList(), ['t2', 't4']);

      // "데이터 시각화 초안"(나) → B: 넘기면 나 6 · B 6 · C 6 → 고르게
      final t2 = r.suggestions[0];
      expect(t2.toUid, 'b');
      expect(t2.roles, ['데이터 시각화']);
      expect(t2.makesUneven, isFalse);

      // "발표 대본 작성"(나) → C: 넘기면 C 8, B 4 → C에게 몰림 (경고, 그래서 뒤로)
      final t4 = r.suggestions[1];
      expect(t4.toUid, 'c');
      expect(t4.makesUneven, isTrue);
    });
  });
}
