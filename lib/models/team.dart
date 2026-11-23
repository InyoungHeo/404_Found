import 'event.dart';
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
    this.weeklyCells = const {},
    this.periods = const [],
    this.scheduleIsPublic = false,
  });

  final String uid;
  final String name;
  final List<String> preferredRoles;
  final List<String> tools;
  final DateTime? joinedAt;

  /// 07에서 칠한 매주 반복 시간표 {칸 번호: 일정 이름} (칸 번호 = 요일(0=월) × 24 + 시)
  final Map<int, String> weeklyCells;

  /// 07에서 넣은 시험기간·특정 날짜 (하루 종일 개인 일정)
  final List<Event> periods;

  /// 일정 내용 공개 여부. false면 팀원에게 "내용 비공개"로 보인다. (25 "일정 내용 공개")
  final bool scheduleIsPublic;

  /// 아바타에 넣을 첫 글자
  String get initial => name.isEmpty ? '?' : name.substring(0, 1);

  factory TeamMember.fromMap(String uid, Map<String, dynamic> map) {
    return TeamMember(
      uid: uid,
      name: map['name'] as String? ?? '',
      preferredRoles: readStringList(map['preferredRoles']),
      tools: readStringList(map['tools']),
      joinedAt: readDate(map['joinedAt']),
      weeklyCells: readWeeklyCells(map['weeklyCells']),
      periods: readPeriods(uid, map['periods']),
      scheduleIsPublic: map['scheduleIsPublic'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'preferredRoles': preferredRoles,
    'tools': tools,
    'joinedAt': joinedAt,
  };
}

// ───────────── 내 일정(07) ↔ Firestore 변환 도우미 ─────────────
// Firestore에는 숫자 키를 가진 Map을 그대로 저장할 수 없어서, 칸 번호를 글자로 바꿔 저장한다.

/// 시간표 → Firestore 저장용 {'25': '수업', ...}
Map<String, String> weeklyCellsToMap(Map<int, String> cells) => {
  for (final e in cells.entries) '${e.key}': e.value,
};

/// Firestore {'25': '수업', ...} → 시간표 {25: '수업', ...}
Map<int, String> readWeeklyCells(Object? value) {
  if (value is! Map) return const {};
  final result = <int, String>{};
  value.forEach((key, name) {
    final cell = int.tryParse('$key');
    if (cell != null && name is String) result[cell] = name;
  });
  return result;
}

/// 시험기간 목록 → Firestore 저장용 [{title, startAt, endAt}, ...]
List<Map<String, dynamic>> periodsToList(List<Event> periods) => [
  for (final p in periods)
    {'title': p.title, 'startAt': p.startAt, 'endAt': p.endAt},
];

/// Firestore [{title, startAt, endAt}, ...] → 시험기간 목록 (주인 = ownerId)
List<Event> readPeriods(String ownerId, Object? value) {
  if (value is! List) return const [];
  final result = <Event>[];
  for (var i = 0; i < value.length; i++) {
    final item = value[i];
    if (item is! Map) continue;
    final start = readDate(item['startAt']);
    final end = readDate(item['endAt']);
    if (start == null || end == null) continue;
    result.add(
      Event(
        id: 'period-$i',
        title: item['title'] as String? ?? '개인 일정',
        type: EventType.personal,
        ownerId: ownerId,
        startAt: start,
        endAt: end,
        allDay: true,
      ),
    );
  }
  return result;
}
