import 'model_utils.dart';

/// AI 제안 처리 상태
enum SuggestionStatus { pending, approved, rejected }

/// 제안에서 바뀌는 값 하나 (예: 담당자 나 → 팀원 B)
class SuggestionChange {
  const SuggestionChange({
    required this.field,
    required this.label,
    required this.before,
    required this.after,
    this.value,
  });

  /// 바뀌는 업무 필드 이름 (예: assigneeId, dueAt)
  final String field;

  /// 화면에 보일 항목 이름 (예: 담당자, 마감)
  final String label;

  /// 지금 값 (화면 표시용 글자)
  final String before;

  /// 제안 값 (화면 표시용 글자)
  final String after;

  /// 승인하면 저장할 값 (assigneeId, dueAt 등)
  final String? value;

  factory SuggestionChange.fromMap(Map<String, dynamic> map) {
    return SuggestionChange(
      field: map['field'] as String? ?? '',
      label: map['label'] as String? ?? '',
      before: map['before'] as String? ?? '',
      after: map['after'] as String? ?? '',
      value: map['value'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'field': field,
        'label': label,
        'before': before,
        'after': after,
        'value': value,
      };
}

/// AI 제안 (08 카드 → 24 승인)
class AiSuggestion {
  const AiSuggestion({
    required this.id,
    required this.taskId,
    required this.summary,
    required this.changes,
    this.reasons = const [],
    this.status = SuggestionStatus.pending,
    this.decidedBy,
    this.createdAt,
  });

  final String id;

  /// 대상 업무 id
  final String taskId;

  /// 카드에 보일 한 줄
  final String summary;

  final List<SuggestionChange> changes;

  /// 이유 목록
  final List<String> reasons;

  final SuggestionStatus status;

  /// 승인·거절한 사람 uid
  final String? decidedBy;

  final DateTime? createdAt;

  factory AiSuggestion.fromMap(String id, Map<String, dynamic> map) {
    final rawChanges = map['changes'];
    return AiSuggestion(
      id: id,
      taskId: map['taskId'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      changes: rawChanges is List
          ? rawChanges
              .whereType<Map<String, dynamic>>()
              .map(SuggestionChange.fromMap)
              .toList()
          : const [],
      reasons: readStringList(map['reasons']),
      status: readEnum(SuggestionStatus.values, map['status'], SuggestionStatus.pending),
      decidedBy: map['decidedBy'] as String?,
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'taskId': taskId,
        'summary': summary,
        'changes': changes.map((c) => c.toMap()).toList(),
        'reasons': reasons,
        'status': status.name,
        'decidedBy': decidedBy,
        'createdAt': createdAt,
      };
}
