import 'model_utils.dart';

/// 로그인한 사용자 (Firestore: users/{uid})
///
/// 회원가입(02), 온보딩(06·07), 마이페이지(25)에서 쓰는 정보.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.school,
    this.major,
    this.preferredRoles = const [],
    this.tools = const [],
    this.showEventDetails = false,
    this.remindDeadline = true,
    this.notifyTeamChanges = true,
    this.fcmToken,
  });

  /// Firebase 로그인 id
  final String uid;
  final String name;
  final String email;
  final String? school;
  final String? major;

  /// 선호 역할 (예: 데이터 시각화, 발표) — AI 업무 추천에 참고
  final List<String> preferredRoles;

  /// 쓸 수 있는 도구 (예: Python, Figma)
  final List<String> tools;

  /// 일정 내용 공개 여부. false면 팀원에게 "내용 비공개"로 보인다.
  final bool showEventDetails;

  /// 마감 리마인드 알림 받기 (D-3 · D-1 · 당일, 지연 알림은 이 설정과 상관없이 항상 감)
  final bool remindDeadline;

  /// 팀 변경 · 피드백 알림 받기
  final bool notifyTeamChanges;

  /// 휴대폰 푸시 알림용 토큰
  final String? fcmToken;

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    return AppUser(
      uid: uid,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      school: map['school'] as String?,
      major: map['major'] as String?,
      preferredRoles: readStringList(map['preferredRoles']),
      tools: readStringList(map['tools']),
      showEventDetails: map['showEventDetails'] as bool? ?? false,
      remindDeadline: map['remindDeadline'] as bool? ?? true,
      notifyTeamChanges: map['notifyTeamChanges'] as bool? ?? true,
      fcmToken: map['fcmToken'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'school': school,
        'major': major,
        'preferredRoles': preferredRoles,
        'tools': tools,
        'showEventDetails': showEventDetails,
        'remindDeadline': remindDeadline,
        'notifyTeamChanges': notifyTeamChanges,
        'fcmToken': fcmToken,
      };
}
