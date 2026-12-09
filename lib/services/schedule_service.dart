import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/temp_store.dart';
import '../models/models.dart';

/// 내 일정(07 시간표·시험기간) 저장.
/// users/{uid}와 내 팀들의 members/{uid} 두 곳에 같은 내용을 저장한다.
class ScheduleService {
  ScheduleService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 내 일정을 저장할 모양으로 만든다
  static Map<String, dynamic> myScheduleData() => {
    'weeklyCells': weeklyCellsToMap(TempStore.myWeeklyCells.value),
    'periods': periodsToList(TempStore.myPeriods.value),
    'scheduleIsPublic': TempStore.showEventDetails.value,
  };

  /// 내 일정을 users와 모든 팀의 members에 한 번에 저장
  static Future<void> saveMySchedule() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('로그인이 필요해요');
    }
    final data = myScheduleData();

    final batch = _db.batch(); // 여러 곳을 한 번에 저장 (하나만 저장되고 나머지는 빠지는 일이 없게)
    batch.set(
      _db.collection('users').doc(user.uid),
      data,
      SetOptions(merge: true),
    );
    for (final team in TempStore.myTeams.value) {
      final member = _db
          .collection('teams')
          .doc(team.id)
          .collection('members')
          .doc(user.uid);
      batch.set(member, data, SetOptions(merge: true));
    }
    await batch.commit();
  }
}
