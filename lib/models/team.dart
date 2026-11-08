import 'model_utils.dart';

/// 팀 (Firestore: teams/{teamId})
///
/// 팀 만들기(04), 초대 코드 참여(05), 팀 목록(03), 팀 홈(08)에서 쓴다.
class Team {
  const Team({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.inviteCode,
    this.course,
    this.finalDueAt,
    this.createdAt,
  });

  final String id;

  /// 팀 이름 (예: 404_FOUND)
  final String name;

  /// 과목명 (예: 데이터사이언스 캡스톤)
  final String? course;

  /// 팀장 uid (팀을 만든 사람)
  final String ownerId;

  /// 팀원 uid 목록 (팀장 포함) — "내가 속한 팀" 찾기에 쓴다
  final List<String> memberIds;

  /// 6자리 초대 코드 (예: A7K2Q9)
  final String inviteCode;

  /// 최종 마감일 (팀 홈의 D-day)
  final DateTime? finalDueAt;

  final DateTime? createdAt;

  /// 이 사람이 팀장인지
  bool isLeader(String uid) => ownerId == uid;

  factory Team.fromMap(String id, Map<String, dynamic> map) {
    return Team(
      id: id,
      name: map['name'] as String? ?? '',
      course: map['course'] as String?,
      ownerId: map['ownerId'] as String? ?? '',
      memberIds: readStringList(map['memberIds']),
      inviteCode: map['inviteCode'] as String? ?? '',
      finalDueAt: readDate(map['finalDueAt']),
      createdAt: readDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'course': course,
        'ownerId': ownerId,
        'memberIds': memberIds,
        'inviteCode': inviteCode,
        'finalDueAt': finalDueAt,
        'createdAt': createdAt,
      };
}

/// 팀 안에서 보이는 팀원 정보 (Firestore: teams/{teamId}/members/{uid})
///
/// 담당자 고르기(10), 팀원 선호 역할(25-1), 지표(16~19)에서 쓴다.
class TeamMember {
  const TeamMember({
    required this.uid,
    required this.name,
    this.preferredRoles = const [],
    this.tools = const [],
    this.joinedAt,
  });

  final String uid;
  final String name;
  final List<String> preferredRoles;
  final List<String> tools;
  final DateTime? joinedAt;

  /// 아바타에 넣을 첫 글자
  String get initial => name.isEmpty ? '?' : name.substring(0, 1);

  factory TeamMember.fromMap(String uid, Map<String, dynamic> map) {
    return TeamMember(
      uid: uid,
      name: map['name'] as String? ?? '',
      preferredRoles: readStringList(map['preferredRoles']),
      tools: readStringList(map['tools']),
      joinedAt: readDate(map['joinedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'preferredRoles': preferredRoles,
        'tools': tools,
        'joinedAt': joinedAt,
      };
}
