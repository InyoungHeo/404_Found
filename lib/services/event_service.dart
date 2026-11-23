import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/event.dart';

/// 팀 일정 Firestore 연결 (20 일정 달력, 21 일정 상세, 22 일정 추가·수정, 23 AI 도우미 회의 추가).
///
/// Firestore 구조
/// ```
/// teams/{teamId}/events/{eventId}   일정 하나 (title, type, ownerId, startAt, endAt, allDay, repeat, isPublic, location, memo, createdBy)
/// ```
/// - type이 team이면 팀 일정, personal이면 22에서 추가한 개인 일정이다.
/// - 07에서 칠한 내 시간표·시험기간은 여기 저장하지 않는다 (B단계에서 따로 저장).
class EventService {
  EventService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 팀의 일정 모음 (teams/{teamId}/events)
  static CollectionReference<Map<String, dynamic>> _events(String teamId) {
    return _db.collection('teams').doc(teamId).collection('events');
  }

  /// 일정 추가 (22 "저장", 23 "팀 일정으로 추가")
  /// 문서 id는 앱에서 만든 일정 id를 그대로 쓴다.
  static Future<void> createEvent({
    required String teamId,
    required Event event,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('로그인이 필요해요');
    }

    await _events(teamId).doc(event.id).set({
      ...event.toMap(),
      'createdBy': uid, // 만든 사람은 로그인한 나
      'createdAt': FieldValue.serverTimestamp(), // 만든 시각은 서버 시각
    });
  }

  /// 일정 수정 (22 수정 모드 "저장")
  /// 만든 사람·만든 시각은 그대로 두고 내용만 바꿈
  static Future<void> updateEvent({
    required String teamId,
    required Event event,
  }) async {
    final data = event.toMap()..remove('createdBy');
    await _events(teamId).doc(event.id).update(data);
  }

  /// 일정 삭제 (21 "삭제")
  static Future<void> deleteEvent({
    required String teamId,
    required String eventId,
  }) async {
    await _events(teamId).doc(eventId).delete();
  }

  /// 그 팀의 일정 목록을 실시간으로 받는다.
  /// 누가 일정을 추가·수정·삭제하면 바로 새 목록이 다시 들어온다. (시작 시각 순서)
  static Stream<List<Event>> watchEvents(String teamId) {
    return _events(teamId).snapshots().map((snapshot) {
      final events = snapshot.docs
          .map((doc) => Event.fromMap(doc.id, doc.data()))
          .toList();
      events.sort((a, b) => a.startAt.compareTo(b.startAt));
      return events;
    });
  }
}
