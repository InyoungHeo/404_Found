import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/temp_store.dart';
import '../models/models.dart';

/// 내 일정(07 시간표·시험기간) Firestore 저장.
///
/// 저장 위치 (두 곳에 같은 내용)
/// ```
/// users/{uid}                    내 원본 — 다시 로그인할 때 불러온다 (AuthService.loadMyProfile)
/// teams/{teamId}/members/{uid}   팀원에게 보여 주기용 — 내가 속한 팀마다 (팀원은 남의 users 문서를 못 읽어서)
///   weeklyCells       {'25': '수업', ...}  매주 반복 시간표 (칸 번호 = 요일(0=월) × 24 + 시)
///   periods           [{title, startAt, endAt}, ...]  시험기간·특정 날짜
///   scheduleIsPublic  true면 팀원에게 일정 이름까지 보임, false면 "내용 비공개"
/// ```
class ScheduleService {
  ScheduleService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// 지금 앱에 있는 내 일정(TempStore)을 저장할 모양으로 만든다.
  /// (팀 만들기·참여할 때 팀원 문서에도 같이 넣으려고 TeamService에서도 쓴다)
  static Map<String, dynamic> myScheduleData() => {
    'weeklyCells': weeklyCellsToMap(TempStore.myWeeklyCells.value),
    'periods': periodsToList(TempStore.myPeriods.value),
    'scheduleIsPublic': TempStore.showEventDetails.value,
  };

  /// 내 일정을 users/{uid}와 내가 속한 모든 팀의 members/{uid}에 한 번에 저장한다.
  /// (07 "완료", 25 "일정 내용 공개" 스위치)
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
