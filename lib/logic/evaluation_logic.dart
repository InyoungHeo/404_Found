/// AI 평가 · 과제물 피드백 계산 규칙 (12~15).
///
/// 총점 계산은 AiEvaluation.totalScore(models/evaluation.dart)에 있고,
/// 여기에는 화면에 보여 줄 값(점수 글자, 지난 버전 대비, 피드백 수)과
/// Firebase 연결 전에 쓰는 "예시 평가 만들기"가 있다.
/// 테스트: test/evaluation_logic_test.dart
library;

import '../models/models.dart';

/// 10점 만점 점수 글자: 9.0 → "9", 7.5 → "7.5"
String scoreText(double score) =>
    score == score.roundToDouble() ? score.toInt().toString() : score.toStringAsFixed(1);

/// 낮은 점수인지 (15 결과 화면에서 빨간색으로 보여 줌): 10점 만점에 5점 이하
bool isLowScore(double score) => score <= 5;

/// 지난 버전 평가 대비 점수 차이 (예: v1 64점 → v2 78점 = +14).
/// 같은 업무의 이전 버전 평가가 없으면 null.
int? scoreDiffFromPrevious(List<AiEvaluation> all, AiEvaluation current) {
  final previous = all
      .where((e) => e.submissionVersion < current.submissionVersion)
      .toList()
    ..sort((a, b) => a.submissionVersion.compareTo(b.submissionVersion));
  if (previous.isEmpty) return null;
  return current.totalScore - previous.last.totalScore;
}

/// "+14" / "-3" / "±0"
String signedText(int value) => value > 0 ? '+$value' : (value < 0 ? '$value' : '±0');

/// 피드백 수 (답글은 빼고 센다) — 12-2 "피드백 3"
int feedbackCount(List<FeedbackComment> comments) =>
    comments.where((c) => c.parentId == null).length;

/// 아직 해결 안 된 수정 요청 수 — 12-2 "미해결 1"
int unresolvedCount(List<FeedbackComment> comments) =>
    comments.where((c) => c.parentId == null && c.isChangeRequest && !c.resolved).length;

/// 평가 기준 항목 종류 → 배지 글자 (13)
String criteriaKindLabel(CriteriaKind kind) => switch (kind) {
      CriteriaKind.base => '기본',
      CriteriaKind.requirement => '교수님',
      CriteriaKind.custom => '직접',
    };

/// ⚠️ 예시 평가 만들기 (Firebase 연결 전 임시).
///
/// TODO(Firebase 연결 후): 이 함수는 지우고 Cloud Function + Gemini(V5 프롬프트) 결과를 쓴다.
///
/// 규칙: 이전 버전 평가가 있으면 그 점수에서 가장 낮은 항목을 2점 올리고,
/// 없으면 모든 항목 7점으로 시작한다. 기준이 바뀌었으면 새 기준의 항목·비중을 따른다.
AiEvaluation makeSampleEvaluation({
  required String id,
  required Criteria criteria,
  required int submissionVersion,
  required AiEvaluation? previous,
  required DateTime createdAt,
}) {
  // 이전 평가의 항목별 점수 (이름으로 찾기)
  final before = {for (final i in previous?.items ?? const <EvaluationItem>[]) i.name: i.score};

  var scores = [for (final item in criteria.items) before[item.name] ?? 7.0];
  if (previous != null && scores.isNotEmpty) {
    // 가장 낮은 항목 하나를 2점 올린다 (최대 10점)
    var lowest = 0;
    for (var i = 1; i < scores.length; i++) {
      if (scores[i] < scores[lowest]) lowest = i;
    }
    scores = [...scores];
    scores[lowest] = (scores[lowest] + 2).clamp(0, 10).toDouble();
  }

  return AiEvaluation(
    id: id,
    submissionVersion: submissionVersion,
    criteriaVersion: criteria.version,
    createdAt: createdAt,
    items: [
      for (var i = 0; i < criteria.items.length; i++)
        EvaluationItem(
          name: criteria.items[i].name,
          weight: criteria.items[i].weight,
          score: scores[i],
          note: '예시 점수예요 · 실제 근거는 AI 연결 후 표시돼요',
        ),
    ],
    suggestions: const ['AI를 연결하면 이 자리에 고칠 점이 나와요'],
  );
}
