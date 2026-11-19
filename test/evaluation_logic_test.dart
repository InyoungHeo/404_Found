import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/evaluation_logic.dart';
import 'package:teamaplus/models/models.dart';

/// AI 평가 · 피드백 계산 규칙 테스트 (logic/evaluation_logic.dart). 실행: flutter test
void main() {
  final evaluations = sampleEvaluations();

  test('예시 평가 기준 v2는 합계 100%', () {
    expect(sampleCriteria().totalWeight, 100);
  });

  test('피그마 15번: 보고서 v2 = 78점, v1 대비 +14', () {
    final t8 = evaluations['t8']!;
    final v2 = t8.firstWhere((e) => e.submissionVersion == 2);
    expect(v2.totalScore, 78);
    expect(scoreDiffFromPrevious(t8, v2), 14);
    expect(signedText(14), '+14');
  });

  test('업무별 최신 점수: 나 80·82·84, B 78·84, C 70·74', () {
    int latest(String id) => evaluations[id]!.last.totalScore;
    expect([latest('t5'), latest('t6'), latest('t7')], [80, 82, 84]);
    expect([latest('t8'), latest('t10')], [78, 84]);
    expect([latest('t15'), latest('t16')], [70, 74]);
  });

  test('점수 글자', () {
    expect(scoreText(9), '9');
    expect(scoreText(7.5), '7.5');
    expect(isLowScore(5), isTrue);
    expect(isLowScore(8), isFalse);
  });

  test('피드백 3 · 미해결 1 (답글과 해결된 요청은 빼고 센다)', () {
    final comments = sampleComments()['t8']!;
    expect(feedbackCount(comments), 3);
    expect(unresolvedCount(comments), 1);
  });

  test('예시 평가: 이전 평가의 가장 낮은 항목을 2점 올린다 (78 → 81)', () {
    final previous = evaluations['t8']!.last;
    final next = makeSampleEvaluation(
      id: 'x',
      criteria: sampleCriteria(),
      submissionVersion: 3,
      previous: previous,
      createdAt: DateTime(2026, 10, 21),
    );
    expect(next.totalScore, 81);
    expect(next.items.firstWhere((i) => i.name == '데이터 출처').score, 7);
  });

  test('예시 평가: 처음이면 모두 7점 → 70점', () {
    final first = makeSampleEvaluation(
      id: 'x',
      criteria: sampleCriteria(),
      submissionVersion: 1,
      previous: null,
      createdAt: DateTime(2026, 10, 21),
    );
    expect(first.totalScore, 70);
    expect(criteriaKindLabel(CriteriaKind.requirement), '교수님');
  });
}
