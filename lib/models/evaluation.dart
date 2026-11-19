import 'model_utils.dart';

/// 평가 항목 종류
enum CriteriaKind {
  /// 기본 항목 (모든 업무 공통)
  base,

  /// 업무 요구사항(교수님 강조사항 포함)에서 뽑은 항목
  requirement,

  /// 팀원이 직접 추가한 항목
  custom,
}

/// 평가 기준의 항목 하나 (예: 문제 정의 25%)
class CriteriaItem {
  const CriteriaItem({
    required this.name,
    required this.weight,
    this.description = '',
    this.kind = CriteriaKind.base,
  });

  /// 항목 이름 (예: 문제 정의)
  final String name;

  /// 설명 (예: 분석 목적이 분명한가)
  final String description;

  /// 비중 % (모든 항목 합계 100)
  final int weight;

  final CriteriaKind kind;

  factory CriteriaItem.fromMap(Map<String, dynamic> map) {
    return CriteriaItem(
      name: map['name'] as String? ?? '',
      description: map['description'] as String? ?? '',
      weight: readInt(map['weight']),
      kind: readEnum(CriteriaKind.values, map['kind'], CriteriaKind.base),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'weight': weight,
        'kind': kind.name,
      };
}

/// 평가 기준 한 버전 (Firestore: teams/{teamId}/criteria/{version})
///
/// 평가 기준 설정(13)에서 저장할 때마다 새 버전이 된다(v1, v2, v3…).
/// 팀원 누구나 저장할 수 있고, 바뀌면 팀원 모두에게 알림이 간다.
class Criteria {
  const Criteria({
    required this.version,
    required this.items,
    this.updatedBy,
    this.updatedAt,
  });

  final int version;
  final List<CriteriaItem> items;
  final String? updatedBy;
  final DateTime? updatedAt;

  /// 비중 합계 (100이어야 저장 가능)
  int get totalWeight => items.fold(0, (sum, item) => sum + item.weight);

  factory Criteria.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    return Criteria(
      version: readInt(map['version'], 1),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(CriteriaItem.fromMap)
              .toList()
          : const [],
      updatedBy: map['updatedBy'] as String?,
      updatedAt: readDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'version': version,
        'items': items.map((i) => i.toMap()).toList(),
        'updatedBy': updatedBy,
        'updatedAt': updatedAt,
      };
}

/// AI 평가 결과의 항목 하나 (예: 문제 정의 9/10, 근거 "…" p.1)
class EvaluationItem {
  const EvaluationItem({
    required this.name,
    required this.weight,
    required this.score,
    this.evidence,
    this.page,
    this.note,
    this.needsCheck = false,
  });

  final String name;

  /// 비중 %
  final int weight;

  /// 10점 만점 점수
  final double score;

  /// 근거 인용문 (PDF 원문)
  final String? evidence;

  /// 근거가 있는 쪽 번호
  final int? page;

  /// AI의 짧은 의견 (예: 1문장뿐이라 짧아요, 표 2·3에 출처 표기 없음)
  final String? note;

  /// "근거 확인 필요" 표시 (인용문이 원문과 90% 미만 일치하거나 같은 근거를 3번 이상 쓴 경우)
  final bool needsCheck;

  factory EvaluationItem.fromMap(Map<String, dynamic> map) {
    return EvaluationItem(
      name: map['name'] as String? ?? '',
      weight: readInt(map['weight']),
      score: readDouble(map['score']),
      evidence: map['evidence'] as String?,
      page: map['page'] is num ? readInt(map['page']) : null,
      note: map['note'] as String?,
      needsCheck: map['needsCheck'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'weight': weight,
        'score': score,
        'evidence': evidence,
        'page': page,
        'note': note,
        'needsCheck': needsCheck,
      };
}

/// AI 평가 결과 (Firestore: teams/{teamId}/tasks/{taskId}/evaluations/{id})
///
/// AI 평가 결과(15), 팀원별 AI 평가 점수(18), 종합 점수(19)에서 쓴다.
/// 총점은 AI가 아니라 코드가 계산한다 (항목 점수 ÷ 10 × 비중의 합).
/// ※ 이름을 Evaluation으로 하면 flutter_test의 같은 이름과 겹쳐서 AiEvaluation으로 했다.
class AiEvaluation {
  const AiEvaluation({
    required this.id,
    required this.submissionVersion,
    required this.criteriaVersion,
    required this.items,
    this.suggestions = const [],
    this.createdAt,
  });

  final String id;

  /// 평가한 과제물 버전
  final int submissionVersion;

  /// 적용한 평가 기준 버전
  final int criteriaVersion;

  final List<EvaluationItem> items;

  /// "이렇게 고치면 점수가 올라가요" 제안
  final List<String> suggestions;

  final DateTime? createdAt;

  /// 총점 (100점 만점, 반올림 정수)
  int get totalScore {
    final total = items.fold<double>(0, (sum, i) => sum + i.score / 10 * i.weight);
    return total.round();
  }

  factory AiEvaluation.fromMap(String id, Map<String, dynamic> map) {
    final rawItems = map['items'];
    return AiEvaluation(
      id: id,
      submissionVersion: readInt(map['submissionVersion'], 1),
      criteriaVersion: readInt(map['criteriaVersion'], 1),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(EvaluationItem.fromMap)
              .toList()
          : const [],
      suggestions: readStringList(map['suggestions']),
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'submissionVersion': submissionVersion,
        'criteriaVersion': criteriaVersion,
        'items': items.map((i) => i.toMap()).toList(),
        'totalScore': totalScore,
        'suggestions': suggestions,
        'createdAt': createdAt,
      };
}
