import 'model_utils.dart';

/// 일정 종류
enum EventType {
  /// 팀 일정 — 달력에서 빨간 칸으로 표시
  team,

  /// 개인 일정 (수업, 알바, 시험기간 등) — 달력에서 사람별 색 점으로 표시
  personal,
}

/// 반복 방식
enum EventRepeat {
  /// 반복 안 함
  none,

  /// 매주 반복 (온보딩 07의 시간표에서 칠한 일정)
  weekly,
}

/// 일정 (Firestore: teams/{teamId}/events/{eventId})
///
/// 디자인 결정(11/8): "바쁨"을 따로 두지 않고 모든 개인 일정을 일정 하나로 다룬다.
/// 내용 공개 여부는 isPublic으로 정한다.
/// 일정(20), 일정 상세(21), 일정 추가(22), 온보딩 내 일정(07), 마이페이지(25)에서 쓴다.
class Event {
  const Event({
    required this.id,
    required this.title,
    required this.type,
    required this.ownerId,
    required this.startAt,
    required this.endAt,
    this.allDay = false,
    this.repeat = EventRepeat.none,
    this.isPublic = false,
    this.location,
    this.memo,
    this.createdBy,
  });

  final String id;
  final String title;
  final EventType type;

  /// 개인 일정이면 그 사람 uid, 팀 일정이면 만든 사람 uid
  final String ownerId;

  final DateTime startAt;
  final DateTime endAt;

  /// 하루 종일 일정인지 (시험기간 등)
  final bool allDay;

  final EventRepeat repeat;

  /// 개인 일정 내용 공개 여부. false면 팀원에게 "내용 비공개"로 보인다.
  final bool isPublic;

  /// 장소 또는 온라인 링크
  final String? location;
  final String? memo;
  final String? createdBy;

  bool get isTeamEvent => type == EventType.team;

  /// 다른 팀원에게 보여 줄 제목 (비공개 개인 일정은 내용을 숨긴다)
  String titleFor(String viewerUid) {
    if (isTeamEvent || isPublic || ownerId == viewerUid) return title;
    return '내용 비공개';
  }

  /// 바뀐 값만 넣어서 새 일정 객체를 만든다 (반복 일정 날짜 옮기기, 공개 여부 바꾸기 등)
  Event copyWith({
    String? id,
    String? title,
    DateTime? startAt,
    DateTime? endAt,
    EventRepeat? repeat,
    bool? isPublic,
  }) {
    return Event(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type,
      ownerId: ownerId,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      allDay: allDay,
      repeat: repeat ?? this.repeat,
      isPublic: isPublic ?? this.isPublic,
      location: location,
      memo: memo,
      createdBy: createdBy,
    );
  }

  /// 두 일정의 시간이 겹치는지 (일정 겹침 주의 표시에 쓴다)
  bool overlaps(Event other) =>
      startAt.isBefore(other.endAt) && other.startAt.isBefore(endAt);

  factory Event.fromMap(String id, Map<String, dynamic> map) {
    final start = readDate(map['startAt']) ?? DateTime.now();
    return Event(
      id: id,
      title: map['title'] as String? ?? '',
      type: readEnum(EventType.values, map['type'], EventType.personal),
      ownerId: map['ownerId'] as String? ?? '',
      startAt: start,
      endAt: readDate(map['endAt']) ?? start,
      allDay: map['allDay'] as bool? ?? false,
      repeat: readEnum(EventRepeat.values, map['repeat'], EventRepeat.none),
      isPublic: map['isPublic'] as bool? ?? false,
      location: map['location'] as String?,
      memo: map['memo'] as String?,
      createdBy: map['createdBy'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'type': type.name,
        'ownerId': ownerId,
        'startAt': startAt,
        'endAt': endAt,
        'allDay': allDay,
        'repeat': repeat.name,
        'isPublic': isPublic,
        'location': location,
        'memo': memo,
        'createdBy': createdBy,
      };
}
