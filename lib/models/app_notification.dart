import 'model_utils.dart';

/// 알림 종류 (알림 화면 26의 아이콘이 종류별로 다르다)
enum NotificationType {
  /// 마감 리마인드 (D-3 · D-1 · 당일)
  deadline,

  /// 마감 지남
  overdue,

  /// 담당자·마감 변경, AI 제안 승인
  change,

  /// 피드백 · 수정 요청
  feedback,

  /// AI 평가 완료
  evaluation,

  /// 평가 기준 변경
  criteria,
}

/// 알림 (Firestore: users/{uid}/notifications/{id})
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body = '',
    this.link,
    this.teamId,
    this.taskId,
    this.read = false,
    this.createdAt,
  });

  final String id;
  final NotificationType type;

  /// 예: [자료 조사 정리] 오늘 마감이에요
  final String title;

  /// 예: 마감 · 오늘 09:00 · 당일 알림
  final String body;

  /// 눌렀을 때 갈 화면 주소 (Routes 값)
  final String? link;

  /// 어느 팀 알림인지 (담당자·마감 변경 알림). 다른 팀을 보고 있을 때 눌러도 그 팀을 열고 이동한다.
  final String? teamId;

  /// 어느 업무 알림인지 (마감·지연 알림은 서버가 저장). link가 없는 옛 알림도 이걸로 업무 상세를 연다.
  final String? taskId;

  /// 읽었는지
  final bool read;

  final DateTime? createdAt;

  factory AppNotification.fromMap(String id, Map<String, dynamic> map) {
    return AppNotification(
      id: id,
      type: readEnum(NotificationType.values, map['type'], NotificationType.change),
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      link: map['link'] as String?,
      teamId: map['teamId'] as String?,
      taskId: map['taskId'] as String?,
      read: map['read'] as bool? ?? false,
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type.name,
        'title': title,
        'body': body,
        'link': link,
        'teamId': teamId,
        'taskId': taskId,
        'read': read,
        'createdAt': createdAt,
      };
}
