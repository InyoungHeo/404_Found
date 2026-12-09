
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../data/team_store.dart';
import '../data/temp_store.dart';
import '../models/models.dart';
import '../router/app_router.dart';
import '../router/routes.dart';

/// 알림 연결: 휴대폰 푸시(FCM) 토큰 저장 + 알림함(26) 실시간 구독
class NotificationService {
  NotificationService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static StreamSubscription<User?>? _authSubscription;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _inboxSubscription;

  /// Firebase 로그인 상태를 감시하고 FCM 토큰 관리 시작
  static Future<void> start() async {
    if (_authSubscription != null) return;

    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _listenInbox(user.uid); // 앱 안 알림 목록 (권한과 상관없이)
        _setupForUser(user);
      } else {
        _tokenSubscription?.cancel();
        _tokenSubscription = null;
        _inboxSubscription?.cancel();
        _inboxSubscription = null;
        _serverInbox = const []; // 다음 사람에게 이전 계정 알림이 남지 않게
      }
    });

    // 푸시를 누르면 그 팀을 열고 11 업무 상세로
    // 1) 앱이 뒤에 켜져 있었을 때
    FirebaseMessaging.onMessageOpenedApp.listen(_openFromPush);
    // 2) 앱이 꺼져 있었을 때: 기억해 두고 로그인 뒤 03에서 연다
    try {
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _rememberPush(initial);
    } catch (e) {
      debugPrint('푸시 확인 오류: $e');
    }
  }

  // ───────────── 푸시를 눌러 업무로 가기 ─────────────

  /// 아직 열지 못한 푸시 (팀 id, 업무 id)
  static String? _pendingTeamId;
  static String? _pendingTaskId;

  /// 서버가 푸시에 넣어 보낸 teamId·taskId 꺼내기
  static (String, String)? _ids(RemoteMessage message) {
    final teamId = message.data['teamId'];
    final taskId = message.data['taskId'];
    if (teamId is! String || taskId is! String) return null;
    return (teamId, taskId);
  }

  /// 앱이 뒤에 있다가 푸시로 열렸을 때: 바로 열어 보고, 안 되면 기억해 둔다
  static void _openFromPush(RemoteMessage message) {
    final ids = _ids(message);
    if (ids == null) return;
    if (_openTask(ids.$1, ids.$2)) return;
    _pendingTeamId = ids.$1;
    _pendingTaskId = ids.$2;
  }

  static void _rememberPush(RemoteMessage message) {
    final ids = _ids(message);
    if (ids == null) return;
    _pendingTeamId = ids.$1;
    _pendingTaskId = ids.$2;
  }

  /// 03이 그려질 때 기억해 둔 푸시가 있으면 그 업무를 연다
  static void openPendingPush() {
    if (_pendingTeamId == null) return;
    if (_tryPending()) return;
    TempStore.myTeams.removeListener(_onTeamsChanged);
    TempStore.myTeams.addListener(_onTeamsChanged);
  }

  static void _onTeamsChanged() {
    if (_tryPending()) TempStore.myTeams.removeListener(_onTeamsChanged);
  }

  static bool _tryPending() {
    final teamId = _pendingTeamId;
    final taskId = _pendingTaskId;
    if (teamId == null || taskId == null) return true; // 할 일 없음
    if (!_openTask(teamId, taskId)) return false;
    _pendingTeamId = null;
    _pendingTaskId = null;
    return true;
  }

  /// 그 팀을 열고 11 업무 상세를 띄운다 (못 열면 false)
  static bool _openTask(String teamId, String taskId) {
    if (_auth.currentUser == null) return false;
    final team = TempStore.teamById(teamId);
    if (team == null) return false;
    if (TeamStore.team.value.id != teamId) TeamStore.openTeam(team);
    appRouter.go(Routes.home);
    appRouter.push(Routes.taskDetail(taskId));
    return true;
  }

  /// 로그인한 사용자의 알림 권한 및 FCM 토큰 설정
  static Future<void> _setupForUser(User user) async {
    try {
      // 알림 권한 요청
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('알림 권한이 거부되었습니다.');
        return;
      }

      // FCM 토큰 발급 (옛 방식이지만 지금도 동작)
      // 향후 개선: register()·onRegistered로 바꾸고 함수도 FID로 보내게 수정
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();

      if (token != null) {
        await _saveToken(user.uid, token);
        debugPrint('FCM 토큰 저장 완료');
      }

      // 토큰이 갱신되면 Firestore에도 자동 저장
      await _tokenSubscription?.cancel();

      // ignore: deprecated_member_use
      _tokenSubscription = _messaging.onTokenRefresh.listen((newToken) {
        if (_auth.currentUser?.uid == user.uid) {
          _saveToken(user.uid, newToken);
        }
      });
    } catch (e) {
      debugPrint('FCM 초기화 오류: $e');
    }
  }

  /// users/{uid}에 FCM 토큰 저장
  static Future<void> _saveToken(String uid, String token) async {
    await _firestore.collection('users').doc(uid).set({
      'fcmToken': token,
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// 마지막으로 서버에서 받은 알림 목록 (25 설정을 바꾸면 이걸로 다시 거른다)
  static List<AppNotification> _serverInbox = const [];

  /// 서버 알림을 알림함에 넣는다 (팀 변경 알림을 껐으면 숨김)
  static void refreshInbox() {
    final fromServer = TempStore.notifyTeamChanges.value
        ? _serverInbox
        : _serverInbox.where((n) => n.type != NotificationType.change).toList();
    // 앱 안에서 만든 알림('n-'으로 시작)은 그대로 두고, 서버 알림만 바꾼다
    final local = TeamStore.notifications.value
        .where((n) => n.id.startsWith('n-'))
        .toList();
    TeamStore.notifications.value = [...fromServer, ...local];
  }

  /// 최신 알림 50개 실시간 구독
  static void _listenInbox(String uid) {
    _inboxSubscription?.cancel();
    _inboxSubscription = _firestore
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen(
      (snapshot) {
        _serverInbox = [
          for (final doc in snapshot.docs)
            AppNotification.fromMap(doc.id, doc.data()),
        ];
        refreshInbox();
      },
      onError: (Object e) {
        debugPrint('알림 목록 불러오기 오류: $e');
      },
    );
  }

  /// 팀원 알림함에 "변경" 알림 쓰기 (푸시 없음)
  static Future<void> sendChangeNotice({
    required String toUid,
    required String teamId,
    required String title,
    required String body,
    String? link,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || toUid.isEmpty || toUid == uid) return; // 나한테는 안 보낸다
    await _firestore.collection('users').doc(toUid).collection('notifications').add({
      'type': NotificationType.change.name,
      'title': title,
      'body': body,
      'link': link,
      'teamId': teamId,
      'createdBy': uid,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 읽음 표시 저장 ('n-' 알림은 건너뜀)
  static Future<void> markRead(List<String> ids) async {
    final uid = _auth.currentUser?.uid;
    final serverIds = ids.where((id) => !id.startsWith('n-')).toList();
    if (uid == null || serverIds.isEmpty) return;
    try {
      final batch = _firestore.batch();
      for (final id in serverIds) {
        batch.update(
          _firestore.collection('users').doc(uid).collection('notifications').doc(id),
          {'read': true},
        );
      }
      await batch.commit();
    } catch (e) {
      debugPrint('알림 읽음 저장 오류: $e');
    }
  }

  /// 로그아웃 전에 이 기기 토큰을 내 문서에서 지운다 (다른 기기 토큰이면 그대로)
  static Future<void> clearMyToken() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    // 토큰이 바뀌어도 다시 저장하지 않게 구독을 먼저 끊는다
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;

    try {
      // ignore: deprecated_member_use
      final myDeviceToken = await _messaging.getToken();
      final ref = _firestore.collection('users').doc(uid);
      final snapshot = await ref.get();
      final savedToken = snapshot.data()?['fcmToken'] as String?;

      if (savedToken != null && savedToken == myDeviceToken) {
        await ref.update({
          'fcmToken': FieldValue.delete(),
          'fcmTokenUpdatedAt': FieldValue.delete(),
        });
        debugPrint('FCM 토큰 삭제 완료 (로그아웃)');
      }
    } catch (e) {
      // 실패해도 로그아웃은 계속한다
      debugPrint('FCM 토큰 삭제 오류: $e');
    }
  }
}
