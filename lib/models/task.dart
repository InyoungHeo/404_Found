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
      };
}
