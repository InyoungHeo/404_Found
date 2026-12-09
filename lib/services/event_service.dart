import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/event.dart';

/// 팀 일정 (teams/{teamId}/events). 07 시간표는 여기 저장하지 않는다.
class EventService {
  EventService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 그 팀의 일정 모음 (teams/{teamId}/events)
  static CollectionReference<Map<String, dynamic>> _events(String teamId) {
    return _db.collection('teams').doc(teamId).collection('events');
  }

  /// 일정 추가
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

  /// 일정 수정 (만든 사람·시각은 그대로)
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

  /// 일정 실시간 구독 (시작 시각 순)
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
