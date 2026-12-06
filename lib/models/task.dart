import 'model_utils.dart';

/// 업무 상태. 디자인 결정(11/8)에 따라 "할 일 / 완료" 두 가지만 쓴다.
enum TaskStatus {
  /// 할 일
  todo,

  /// 완료
  done,
}

/// 리마인드 시점 (새 업무 화면 10의 D-3 · D-1 · 당일 · 지연)
enum ReminderTiming { d3, d1, dDay, overdue }

/// 과제 유형 목록 (10 새 업무 "과제 유형", 필수). 고른 이름을 그대로 저장한다.
/// "기타"를 고르면 사람이 직접 쓴 유형을 저장한다.
const assignmentTypes = <String>[
  '보고서',
  '데이터 분석 보고서',
  '발표 자료 (PPT)',
  '기획서 · 제안서',
  '실험 · 실습 보고서',
  '에세이 · 감상문',
];

/// 과제 유형 목록의 "기타 (직접 입력)" 항목 값
const assignmentTypeOther = '기타';

/// 업무 (Firestore: teams/{teamId}/tasks/{taskId})
///
/// 업무 목록(09), 새 업무·수정(10), 업무 상세(11), 지표(16~19)에서 쓴다.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.assigneeId,
    required this.dueAt,
    this.description = '',
    this.status = TaskStatus.todo,
    this.completedAt,
    this.reminders = const [
      ReminderTiming.d3,
      ReminderTiming.d1,
      ReminderTiming.dDay,
    ],
    this.createdBy,
    this.createdAt,
    this.difficulty,
    this.requiredRoles = const [],
    this.assignmentType = '',
  });

  final String id;

  /// 업무 이름 (예: 자료 조사 정리)
  final String title;

  /// 설명 · 요구사항 (교수님 강조사항 포함). AI 평가 기준을 뽑을 때도 쓴다.
  final String description;

  /// 담당자 uid
  final String assigneeId;

  /// 마감 시각
  final DateTime dueAt;

  final TaskStatus status;

  /// 완료 처리한 시각 (마감 준수율 계산에 쓴다)
  final DateTime? completedAt;

  /// 받을 리마인드 시점
  final List<ReminderTiming> reminders;

  final String? createdBy;
  final DateTime? createdAt;

  /// 난이도: 1 쉬움 · 2 보통 · 3 어려움 (정하지 않았으면 null)
  /// 새 업무 화면에서 AI가 팀의 다른 업무와 비교해 제안하고, 사람이 확정한다.
  /// 담당자 추천(남은 업무 부담·누적 분배)과 이후 평가 지표에 쓴다.
  final int? difficulty;

  /// 이 업무에 필요한 역할 (AI가 팀원 선호 역할 중에서 고른 것)
  final List<String> requiredRoles;

  /// 과제 유형 (예: 데이터 분석 보고서). 새 업무에서 필수로 고른다.
  /// 이 기능 전에 만든 업무는 빈 문자열이고, 그때는 AI가 설명·제출물에서 유형을 파악한다.
  final String assignmentType;

  /// 계산용 난이도: 정하지 않은 업무는 보통(2)으로 본다
  int get difficultyOrDefault => difficulty ?? 2;

  bool get isDone => status == TaskStatus.done;

  /// 기한 안에 끝냈는지 (완료한 업무만 의미 있음)
  /// 마감 준수율 = 기한 안에 끝낸 업무 수 ÷ 완료한 업무 수
  bool get isOnTime =>
      isDone && completedAt != null && !completedAt!.isAfter(dueAt);

  /// 마감이 지났는데 아직 완료 안 됐는지
  bool isOverdue(DateTime now) => !isDone && now.isAfter(dueAt);

  /// 바뀐 값만 넣어서 새 업무 객체를 만든다 (완료 처리 등)
  Task copyWith({
    String? title,
    String? description,
    String? assigneeId,
    DateTime? dueAt,
    TaskStatus? status,
    DateTime? completedAt,
    List<ReminderTiming>? reminders,
    int? difficulty,
    List<String>? requiredRoles,
    String? assignmentType,
    // true면 난이도를 "안 정함"(null)으로 지운다 (copyWith는 null을 "안 바꿈"으로 보기 때문)
    bool clearDifficulty = false,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      assigneeId: assigneeId ?? this.assigneeId,
      dueAt: dueAt ?? this.dueAt,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      reminders: reminders ?? this.reminders,
      createdBy: createdBy,
      createdAt: createdAt,
      difficulty: clearDifficulty ? null : (difficulty ?? this.difficulty),
      requiredRoles: requiredRoles ?? this.requiredRoles,
      assignmentType: assignmentType ?? this.assignmentType,
    );
  }

  factory Task.fromMap(String id, Map<String, dynamic> map) {
    return Task(
      id: id,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      assigneeId: map['assigneeId'] as String? ?? '',
      dueAt: readDate(map['dueAt']) ?? DateTime.now(),
      status: readEnum(TaskStatus.values, map['status'], TaskStatus.todo),
      completedAt: readDate(map['completedAt']),
      reminders: readStringList(map['reminders'])
          .map((name) => readEnum(ReminderTiming.values, name, ReminderTiming.d1))
          .toList(),
      createdBy: map['createdBy'] as String?,
      createdAt: readDate(map['createdAt']),
      difficulty: _readDifficulty(map['difficulty']),
      requiredRoles: readStringList(map['requiredRoles']),
      assignmentType: (map['assignmentType'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'description': description,
        'assigneeId': assigneeId,
        'dueAt': dueAt,
        'status': status.name,
        'completedAt': completedAt,
        'reminders': reminders.map((r) => r.name).toList(),
        'createdBy': createdBy,
        'createdAt': createdAt,
        'difficulty': difficulty,
        'requiredRoles': requiredRoles,
        'assignmentType': assignmentType,
      };

  /// 1~3이 아닌 값은 정하지 않은 것(null)으로 본다
  static int? _readDifficulty(Object? value) {
    final n = (value as num?)?.toInt();
    return n != null && n >= 1 && n <= 3 ? n : null;
  }
}
