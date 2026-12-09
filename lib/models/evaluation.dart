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

/// 평가 기준 한 버전 (13, 저장할 때마다 새 버전)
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

  /// "근거 확인 필요" (항목 누락, 근거 없음, 같은 근거 3번 이상)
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

/// 주요 개선사항 하나 (15-1): 수정할 부분 · 문제점 · 개선 방향
class EvaluationImprovement {
  const EvaluationImprovement({
    required this.location,
    required this.problem,
    required this.fix,
    this.page,
    this.summary = '',
  });

  /// 수정할 부분 (문제가 있는 내용이나 위치, 예: 표 2·3, 결론 앞 한계 서술)
  final String location;

  /// 쪽 번호 (모르면 null)
  final int? page;

  /// 문제점: 무엇이 부족하거나 잘못되었는지
  final String problem;

  /// 개선 방향: 어떻게 고치거나 보완하면 되는지
  final String fix;

  /// 15 첫 화면 3줄 요약에 쓰는 한두 문장
  final String summary;

  /// 카드 제목 (예: 표 2·3 (p.4))
  String get title {
    // AI가 붙인 장·절 번호(예: "5. 결론")는 카드 번호와 겹쳐서 뗀다
    final cleaned = location.trim().replaceFirst(RegExp(r'^(\d+\.)+\d*\s+'), '');
    final base = cleaned.isEmpty ? '개선할 부분' : cleaned;
    return page == null ? base : '$base (p.$page)';
  }

  factory EvaluationImprovement.fromMap(Map<String, dynamic> map) {
    return EvaluationImprovement(
      location: map['location'] as String? ?? '',
      page: map['page'] is num && readInt(map['page']) > 0 ? readInt(map['page']) : null,
      problem: map['problem'] as String? ?? '',
      fix: map['fix'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'location': location,
        'page': page,
        'problem': problem,
        'fix': fix,
        'summary': summary,
      };
}

/// AI 평가 결과 (tasks/{taskId}/evaluations).
/// 총점은 코드가 계산한다 (항목 점수 ÷ 10 × 비중의 합).
/// flutter_test의 Evaluation과 이름이 겹쳐서 AiEvaluation으로 했다.
class AiEvaluation {
  const AiEvaluation({
    required this.id,
    required this.submissionVersion,
    required this.criteriaVersion,
    required this.items,
    this.suggestions = const [],
    this.improvements = const [],
    this.createdAt,
  });

  final String id;

  /// 평가한 과제물 버전
  final int submissionVersion;

  /// 적용한 평가 기준 버전
  final int criteriaVersion;

  final List<EvaluationItem> items;

  /// 주요 개선사항 한두 문장 요약 (15 첫 화면, 지표 화면 "개선점 N개")
  final List<String> suggestions;

  /// 주요 개선사항 (15-1). 항목별 점수는 지표 계산용으로 따로 저장
  final List<EvaluationImprovement> improvements;

  /// 상세보기에 보여 줄 개선사항 (예전 평가는 요약 문장으로 대신)
  List<EvaluationImprovement> get improvementList => improvements.isNotEmpty
      ? improvements
      : [
          for (final s in suggestions)
            EvaluationImprovement(location: '', problem: '', fix: s, summary: s),
        ];

  /// 15 첫 화면 요약 줄 (개선사항마다 한 줄)
  List<String> get summaryLines => [
        for (final i in improvementList)
          i.summary.trim().isNotEmpty ? i.summary.trim() : i.fix.trim(),
      ];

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
      improvements: map['improvements'] is List
          ? (map['improvements'] as List)
              .whereType<Map>()
              .map((m) => EvaluationImprovement.fromMap(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'submissionVersion': submissionVersion,
        'criteriaVersion': criteriaVersion,
        'items': items.map((i) => i.toMap()).toList(),
        'totalScore': totalScore,
        'suggestions': suggestions,
        'improvements': improvements.map((i) => i.toMap()).toList(),
        'createdAt': createdAt,
      };
}
