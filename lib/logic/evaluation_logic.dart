/// AI 평가 화면용 계산 (점수 글자, 지난 버전 대비, 피드백 수).
library;

import '../models/models.dart';

/// 10점 만점 점수 글자: 9.0 → "9", 7.5 → "7.5"
String scoreText(double score) =>
    score == score.roundToDouble() ? score.toInt().toString() : score.toStringAsFixed(1);

/// 낮은 점수인지 (10점 만점에 5점 이하)
bool isLowScore(double score) => score <= 5;

/// 지난 버전 대비 점수 차이 (이전 평가가 없으면 null)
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

/// 예시 평가 만들기 (테스트·예시 데이터용, 실제 평가는 GeminiService)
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
