import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/models/models.dart';
import 'package:teamaplus/theme/app_colors.dart';

/// 기본 테스트.
///
/// 화면을 띄우는 테스트는 글꼴을 인터넷에서 받아야 해서 여기서는 하지 않는다.
/// 계산 규칙(마감 준수율, 점수, 일정 공개 등)을 확인한다.
/// 실행: flutter test
void main() {
  test('피그마 색 값이 그대로 들어 있다', () {
    expect(AppColors.primary.toARGB32(), 0xFF0D1B3E);
    expect(AppColors.alert.toARGB32(), 0xFFB4432B);
    expect(AppColors.members.length, 3);
  });

  group('업무', () {
    final due = DateTime(2026, 10, 26, 23, 59);

    test('마감 전에 완료하면 기한 내 완료', () {
      final task = Task(
        id: 't1',
        title: '자료 조사 정리',
        assigneeId: 'me',
        dueAt: due,
        status: TaskStatus.done,
        completedAt: DateTime(2026, 10, 25),
      );
      expect(task.isOnTime, isTrue);
    });

    test('마감 뒤에 완료하면 지연', () {
      final task = Task(
        id: 't2',
        title: '발표 자료',
        assigneeId: 'me',
        dueAt: due,
        status: TaskStatus.done,
        completedAt: DateTime(2026, 10, 27),
      );
      expect(task.isOnTime, isFalse);
    });

    test('Firestore 값에서 읽고 다시 저장해도 같다', () {
      final map = {
        'title': '자료 조사 정리',
        'assigneeId': 'me',
        'dueAt': due,
        'status': 'done',
        'reminders': ['d3', 'dDay'],
      };
      final task = Task.fromMap('t3', map);
      expect(task.isDone, isTrue);
      expect(task.reminders, [ReminderTiming.d3, ReminderTiming.dDay]);
      expect(task.toMap()['status'], 'done');
    });

    test('모르는 상태 값은 할 일로 읽는다', () {
      final task = Task.fromMap('t4', {'status': 'inProgress', 'dueAt': due});
      expect(task.status, TaskStatus.todo);
    });
  });

  test('AI 평가 총점은 코드가 계산한다 (피그마 15번 예시 = 78점)', () {
    const evaluation = AiEvaluation(
      id: 'e1',
      submissionVersion: 2,
      criteriaVersion: 2,
      items: [
        EvaluationItem(name: '문제 정의', weight: 25, score: 9),
        EvaluationItem(name: '분석 과정', weight: 20, score: 8),
        EvaluationItem(name: '결과 해석', weight: 15, score: 8),
        EvaluationItem(name: '데이터 출처', weight: 15, score: 5),
        EvaluationItem(name: '한계점 서술', weight: 25, score: 8),
      ],
    );
    expect(evaluation.totalScore, 78);
  });

  test('비공개 개인 일정은 다른 팀원에게 내용이 숨겨진다', () {
    final event = Event(
      id: 'ev1',
      title: '중간고사',
      type: EventType.personal,
      ownerId: 'b',
      startAt: DateTime(2026, 10, 20),
      endAt: DateTime(2026, 10, 24),
    );
    expect(event.titleFor('b'), '중간고사');
    expect(event.titleFor('me'), '내용 비공개');
  });
}
