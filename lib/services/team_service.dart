import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/temp_store.dart';
import '../models/models.dart';
import 'schedule_service.dart';

/// 팀 데이터 Firestore 연결 (03 팀 목록, 04 팀 만들기, 05 초대 코드 참여, 06·06-1 역할).
///
/// Firestore 구조
/// ```
/// teams/{teamId}                팀 정보 (name, course, ownerId, memberIds, inviteCode, finalDueAt, createdAt)
/// teams/{teamId}/members/{uid}  팀원 정보 (name, preferredRoles, tools, joinedAt,
///                               weeklyCells·periods·scheduleIsPublic = 07 내 시간표, ScheduleService가 저장)
/// users/{uid}.preferredRoles    내 기본 선호 역할 (06, 25 "선호 역할 수정")
/// ```
///
/// 화면은 TempStore.myTeams를 보면 된다.
/// 로그인하면 start()가 "내가 속한 팀"을 실시간으로 받아 TempStore.myTeams에 넣어 준다.
/// 팀 안의 업무·일정은 TaskService·EventService, 팀원 목록 실시간 구독은 watchMembers (TeamStore가 부른다).
class TeamService {
  TeamService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static CollectionReference<Map<String, dynamic>> get _teams =>
      _db.collection('teams');

  /// 로그인한 내 uid (로그인 안 했으면 null)
  static String? get myUid => _auth.currentUser?.uid;

  static StreamSubscription<User?>? _authSub;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _teamsSub;

  /// 앱 시작 때 한 번 부른다 (main.dart).
  /// 로그인하면 내 팀 목록 구독을 시작하고, 로그아웃하면 목록을 비운다.
  static void start() {
    _authSub ??= _auth.authStateChanges().listen((user) {
      _teamsSub?.cancel();
      _teamsSub = null;
      if (user == null) {
        TempStore.myTeams.value = const [];
        return;
      }
      _teamsSub = _teams
          .where('memberIds', arrayContains: user.uid)
          .snapshots()
          .listen((snap) {
            final teams =
                snap.docs.map((d) => Team.fromMap(d.id, d.data())).toList()
                  // 최근에 만든 팀이 위로 (createdAt이 아직 없으면 맨 위)
                  ..sort(
                    (a, b) => (b.createdAt ?? DateTime(9999)).compareTo(
                      a.createdAt ?? DateTime(9999),
                    ),
                  );
            TempStore.myTeams.value = teams;
          }, onError: (Object e) {
            // 실패해도 앱이 멈추지 않게 원인만 터미널에 남긴다 (예: 보안 규칙 permission-denied)
            debugPrint('팀 목록 불러오기 오류: $e');
          });
    });
  }

  /// 로그인 확인. 로그인 안 했으면 오류.
  static User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요');
    return user;
  }

  /// 팀원 문서에 넣을 내 이름 (프로필 이름 → Google 이름 → 이메일 앞부분)
  static String _myDisplayName(User user) {
    final name = TempStore.myName.value.trim();
    if (name.isNotEmpty && name != '[이름]') return name;
    if ((user.displayName ?? '').isNotEmpty) return user.displayName!;
    return (user.email ?? '팀원').split('@').first;
  }

  // ───────────── 04 팀 만들기 ─────────────

  /// 새 팀을 만든다. 만든 사람이 팀장이 된다.
  /// 초대 코드는 다른 팀과 겹치지 않을 때까지 새로 뽑는다.
  static Future<Team> createTeam({
    required String name,
    String? course,
    DateTime? finalDueAt,
  }) async {
    final user = _requireUser();
    final code = await _uniqueInviteCode();
    final doc = _teams.doc(); // 새 문서 id 미리 받기

    final batch = _db.batch();
    batch.set(doc, {
      'name': name,
      'course': course,
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'inviteCode': code,
      'finalDueAt': finalDueAt == null ? null : Timestamp.fromDate(finalDueAt),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(doc.collection('members').doc(user.uid), _memberData(user));
    await batch.commit();

    final team = Team(
      id: doc.id,
      name: name,
      course: course,
      ownerId: user.uid,
      memberIds: [user.uid],
      inviteCode: code,
      finalDueAt: finalDueAt,
      createdAt: DateTime.now(),
    );
    _putInMyTeams(team);
    return team;
  }

  /// 겹치지 않는 6자리 초대 코드 (헷갈리는 0·O·1·I 제외)
  static Future<String> _uniqueInviteCode() async {
    final random = Random();
    for (var i = 0; i < 5; i++) {
      final code = TempStore.generateInviteCode(random);
      final same = await _teams
          .where('inviteCode', isEqualTo: code)
          .limit(1)
          .get();
      if (same.docs.isEmpty) return code;
    }
    throw StateError('초대 코드를 만들지 못했어요. 다시 시도해 주세요.');
  }

  // ───────────── 05 초대 코드로 참여 ─────────────

  /// 초대 코드로 팀 찾기. 없으면 null.
  static Future<Team?> findTeamByCode(String code) async {
    final snap = await _teams
        .where('inviteCode', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final d = snap.docs.first;
    return Team.fromMap(d.id, d.data());
  }

  /// 팀원 이름 목록 {uid: 이름} — 05 팀 정보 카드에 팀장·팀원 이름을 보여 줄 때
  static Future<Map<String, String>> memberNames(String teamId) async {
    final snap = await _teams.doc(teamId).collection('members').get();
    return {
      for (final d in snap.docs) d.id: (d.data()['name'] as String?) ?? '팀원',
    };
  }

  /// 그 팀의 팀원 목록을 실시간으로 받는다 (teams/{teamId}/members).
  /// 팀원이 참여하거나 역할·07 시간표를 바꾸면 바로 새 목록이 다시 들어온다. (TeamStore.openTeam이 부른다)
  static Stream<List<TeamMember>> watchMembers(String teamId) {
    return _teams
        .doc(teamId)
        .collection('members')
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => TeamMember.fromMap(d.id, d.data())).toList(),
        );
  }

  /// 팀에 참여한다: memberIds에 나를 넣고, members에 내 정보를 만든다.
  static Future<Team> joinTeam(Team team) async {
    final user = _requireUser();
    final ref = _teams.doc(team.id);
    final batch = _db.batch();
    batch.update(ref, {
      'memberIds': FieldValue.arrayUnion([user.uid]),
    });
    batch.set(
      ref.collection('members').doc(user.uid),
      _memberData(user),
      SetOptions(merge: true),
    );
    await batch.commit();

    final joined = Team(
      id: team.id,
      name: team.name,
      course: team.course,
      ownerId: team.ownerId,
      memberIds: {...team.memberIds, user.uid}.toList(),
      inviteCode: team.inviteCode,
      finalDueAt: team.finalDueAt,
      createdAt: team.createdAt,
    );
    _putInMyTeams(joined);
    return joined;
  }

  // ───────────── 06 · 06-1 역할 ─────────────

  /// 06-1: 이 팀에서 맡을 역할 저장 (teams/{teamId}/members/{uid}.preferredRoles)
  static Future<void> saveTeamRoles(String teamId, List<String> roles) async {
    final user = _requireUser();
    await _teams.doc(teamId).collection('members').doc(user.uid).set({
      'preferredRoles': roles,
      'name': _myDisplayName(user),
    }, SetOptions(merge: true));
  }

  /// 06 · 25: 내 기본 선호 역할 저장 (users/{uid}.preferredRoles)
  static Future<void> saveMyDefaultRoles(List<String> roles) async {
    final user = _requireUser();
    await _db.collection('users').doc(user.uid).set({
      'preferredRoles': roles,
    }, SetOptions(merge: true));
  }

  // ───────────── 25 팀 나가기 · 팀 삭제 ─────────────

  /// 25 팀 나가기 (팀원만. 팀장은 나갈 수 없고 팀 삭제를 쓴다).
  /// 아래 4가지를 배치(한 번에)로 처리해서, 중간에 끊겨도 반만 나가지는 일이 없게 한다.
  /// 1) 내가 맡은 업무 → 담당자 비우기 (화면에는 "미배정", 다른 팀원이 10에서 다시 정함)
  /// 2) 이 팀에 올린 내 개인 일정 지우기 (팀 일정은 그대로 둔다)
  /// 3) 내 팀원 문서 지우기 (이 팀에서 고른 역할 · 07 시간표)
  /// 4) 팀 memberIds에서 나 빼기
  static Future<void> leaveTeam(Team team) async {
    final user = _requireUser();
    if (team.ownerId == user.uid) {
      throw StateError('팀장은 팀을 나갈 수 없어요. 팀을 삭제해 주세요.');
    }
    final ref = _teams.doc(team.id);

    final myTasks = await ref
        .collection('tasks')
        .where('assigneeId', isEqualTo: user.uid)
        .get();
    // 내 일정만 가져온 뒤 개인 일정만 고른다 (필드 두 개로 거르면 색인이 필요할 수 있어서)
    final myEvents = await ref
        .collection('events')
        .where('ownerId', isEqualTo: user.uid)
        .get();

    final batch = _db.batch();
    for (final d in myTasks.docs) {
      batch.update(d.reference, {'assigneeId': ''});
    }
    for (final d in myEvents.docs) {
      if (d.data()['type'] == 'personal') batch.delete(d.reference);
    }
    batch.delete(ref.collection('members').doc(user.uid));
    batch.update(ref, {
      'memberIds': FieldValue.arrayRemove([user.uid]),
    });
    await batch.commit();

    _removeFromMyTeams(team.id);
  }

  /// 25 팀 삭제 (팀장만). 앱은 팀 문서 하나만 지운다.
  /// 팀 아래 업무·팀원·일정·게시판·과제물 PDF는 서버(Cloud Function cleanupDeletedTeam)가 정리한다.
  static Future<void> deleteTeam(Team team) async {
    final user = _requireUser();
    if (team.ownerId != user.uid) {
      throw StateError('팀 삭제는 팀장만 할 수 있어요.');
    }
    await _teams.doc(team.id).delete();
    _removeFromMyTeams(team.id);
  }

  // ───────────── 도우미 ─────────────

  /// 팀원 문서 내용 (처음 만들 때)
  static Map<String, dynamic> _memberData(User user) => {
    'name': _myDisplayName(user),
    'preferredRoles': TempStore.myRoles.value,
    'tools': const <String>[],
    // 내 시간표·시험기간도 같이 넣어서, 팀원 달력에 바로 보이게
    ...ScheduleService.myScheduleData(),
    'joinedAt': FieldValue.serverTimestamp(),
  };

  /// 나가거나 지운 팀을 실시간 목록이 오기 전에 내 팀 목록에서 먼저 뺀다.
  static void _removeFromMyTeams(String teamId) {
    TempStore.myTeams.value =
        TempStore.myTeams.value.where((t) => t.id != teamId).toList();
  }

  /// 실시간 목록이 도착하기 전에도 바로 보이게 내 팀 목록에 먼저 넣어 둔다.
  static void _putInMyTeams(Team team) {
    TempStore.myTeams.value = [
      team,
      ...TempStore.myTeams.value.where((t) => t.id != team.id),
    ];
  }
}
