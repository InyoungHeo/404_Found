import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/models/models.dart';

/// 업무 모델 테스트 (models/task.dart) — 과제 유형 저장·불러오기
void main() {
  final base = Task(
    id: 't1',
    title: '지역별 데이터 시각화',
    assigneeId: 'me',
    dueAt: DateTime(2026, 12, 10, 23, 59),
    assignmentType: '데이터 분석 보고서',
  );

  test('과제 유형이 Firestore 저장 → 불러오기에서 그대로 남는다', () {
    final back = Task.fromMap('t1', base.toMap());
    expect(back.assignmentType, '데이터 분석 보고서');
  });

  test('예전 업무(과제 유형 없음)는 빈 문자열로 읽는다', () {
    final map = base.toMap()..remove('assignmentType');
    expect(Task.fromMap('t1', map).assignmentType, '');
  });

  test('copyWith로 완료 처리해도 과제 유형이 빠지지 않는다', () {
    final done = base.copyWith(status: TaskStatus.done, completedAt: DateTime(2026, 12, 9));
    expect(done.assignmentType, '데이터 분석 보고서');
  });

  test('과제 유형 목록에 "기타"는 따로 있고 목록 안에는 없다', () {
    expect(assignmentTypes, isNot(contains(assignmentTypeOther)));
    expect(assignmentTypes, contains('발표 자료 (PPT)'));
  });
}
