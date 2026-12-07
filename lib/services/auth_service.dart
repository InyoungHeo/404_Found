import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/team_store.dart';
import '../data/temp_store.dart';
import '../models/app_user.dart';
import '../models/team.dart';
import 'notification_service.dart';

class AuthService {
  AuthService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Google 로그인 초기화는 한 번만 실행
  static Future<void>? _googleSignInInit;

  static Future<void> _initializeGoogleSignIn() {
    return _googleSignInInit ??= GoogleSignIn.instance.initialize(
      serverClientId: '798901745079-mqov1pqgrfk3j38j7g1hjdfk9a0iah0l.apps.googleusercontent.com',
    );
  }

  /// 현재 로그인한 사용자
  static User? get currentUser => _auth.currentUser;

  /// Google 계정으로 로그인
  ///
  /// 기기에 저장된 예전 Google ID 토큰이 만료돼서 Firebase가 거절하면
  /// (firebase_auth/invalid-credential: "ID Token … is stale")
  /// Google 연결을 끊어(disconnect, 실패하면 signOut) 저장된 토큰을 지우고 한 번만 다시 로그인한다.
  /// 사용자는 계정 선택 창에서 계정을 한 번 더 고르기만 하면 된다.
  /// isRetry: 다시 시도하는 중인지 (두 번째도 실패하면 더 반복하지 않고 오류를 넘긴다)
  static Future<UserCredential?> signInWithGoogle({bool isRetry = false}) async {
    await _initializeGoogleSignIn();

    try {
      final googleUser = await GoogleSignIn.instance.authenticate();

      final googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception('Google ID 토큰을 가져오지 못했습니다.');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);

      final userCredential = await _auth.signInWithCredential(credential);

      await _saveUserInfo(userCredential.user!);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-credential' && !isRetry) {
        debugPrint('Google 토큰이 만료돼서 Google 연결 해제 후 다시 로그인: ${e.message}');
        try {
          // signOut만으로는 기기(Google Play 서비스)에 남은 토큰이 그대로 다시 올 수 있어서
          // disconnect로 이 앱의 Google 연결을 끊어 새 토큰을 받게 한다
          await GoogleSignIn.instance.disconnect();
        } catch (disconnectError) {
          debugPrint('Google 연결 해제 오류: $disconnectError');
          try {
            await GoogleSignIn.instance.signOut();
          } catch (signOutError) {
            // 로그아웃까지 실패해도 다시 로그인은 시도해 본다
            debugPrint('Google 로그아웃 오류: $signOutError');
          }
        }
        return signInWithGoogle(isRetry: true);
      }
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }

      rethrow;
    }
  }

  /// Firestore users/{uid}에 사용자 정보 저장
  static Future<void> _saveUserInfo(User user) async {
    final userRef = _firestore.collection('users').doc(user.uid);

    final snapshot = await userRef.get();

    if (snapshot.exists) {
      // 기존 사용자의 이름은 유지하고 이메일만 갱신
      await userRef.set({'email': user.email ?? ''}, SetOptions(merge: true));
    } else {
      // 최초 로그인 사용자 기본 정보 생성
      final appUser = AppUser(
        uid: user.uid,
        name: user.displayName ?? '',
        email: user.email ?? '',
      );

      await userRef.set({...appUser.toMap(), 'profileCompleted': false});
    }
  }

  /// 프로필 등록이 필요한 사용자 확인
  static Future<bool> needsProfileSetup() async {
    final user = _auth.currentUser;

    if (user == null) {
      return false;
    }

    final snapshot = await _firestore.collection('users').doc(user.uid).get();

    // 문서가 없거나 프로필 등록이 완료되지 않았다면 true
    return !snapshot.exists || snapshot.data()?['profileCompleted'] != true;
  }

  /// Firestore에 저장된 TeamA+ 이름 가져오기
  static Future<String> getProfileName() async {
    final user = _auth.currentUser;

    if (user == null) {
      return '';
    }

    final snapshot = await _firestore.collection('users').doc(user.uid).get();

    return snapshot.data()?['name'] ?? '';
  }

  /// 프로필 등록 완료 및 Firestore 저장
  static Future<void> completeProfile({required String name}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('로그인된 사용자가 없습니다.');
    }

    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw Exception('이름을 입력해 주세요.');
    }

    await _firestore.collection('users').doc(user.uid).set({
      'name': trimmedName,
      'email': user.email ?? '',
      'profileCompleted': true,
    }, SetOptions(merge: true));
  }

  /// 기존 사용자가 다시 로그인했을 때 Firestore users/{uid}에서 내 정보를 불러와
  /// 앱 메모리(TempStore)에 넣는다. (이름, 이메일, 기본 선호 역할)
  /// → 06-1에서 역할이 미리 체크되고, 25 마이페이지에 선호 역할이 보인다.
  static Future<void> loadMyProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final snapshot = await _firestore.collection('users').doc(user.uid).get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    final profile = AppUser.fromMap(user.uid, data);

    TempStore.myName.value = profile.name;
    TempStore.myEmail.value = user.email ?? profile.email;
    TempStore.myRoles.value = profile.preferredRoles;
    // 07에서 저장해 둔 내 시간표·시험기간, 25 "일정 내용 공개" 설정
    TempStore.myWeeklyCells.value = readWeeklyCells(data['weeklyCells']);
    TempStore.myPeriods.value = readPeriods(user.uid, data['periods']);
    TempStore.showEventDetails.value =
        data['scheduleIsPublic'] as bool? ?? false;
    // 25 "마감 리마인드" 설정 (저장한 적 없으면 켜짐)
    TempStore.remindDeadline.value = profile.remindDeadline;
    // 25 "팀 변경 · 피드백 알림" 설정 (저장한 적 없으면 켜짐)
    TempStore.notifyTeamChanges.value = profile.notifyTeamChanges;
    // 알림 목록을 설정보다 먼저 받아 왔을 수 있어서, 불러온 설정으로 한 번 더 거른다
    NotificationService.refreshInbox();
  }

  /// 25 "마감 리마인드" 켜기·끄기 → users/{uid}.remindDeadline에 저장
  /// 매일 9시 알림 함수(sendDeadlineReminders)가 이 값이 false인 사람에게는 마감 알림을 보내지 않는다.
  /// 화면이 바로 바뀌도록 먼저 앱 메모리를 바꾸고, 저장에 실패하면 원래 값으로 되돌린다.
  static Future<void> setRemindDeadline(bool on) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final before = TempStore.remindDeadline.value;
    TempStore.remindDeadline.value = on;
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'remindDeadline': on,
      }, SetOptions(merge: true));
    } catch (e) {
      TempStore.remindDeadline.value = before;
      rethrow;
    }
  }

  /// 25 "팀 변경 · 피드백 알림" 켜기·끄기 → users/{uid}.notifyTeamChanges에 저장
  /// 끄면 팀원이 보낸 담당자·마감 변경 알림(change)을 26 알림 목록에서 숨긴다 (NotificationService).
  /// 다시 로그인해도 설정이 유지되도록 Firestore에 저장한다. 실패하면 원래 값으로 되돌린다.
  static Future<void> setNotifyTeamChanges(bool on) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final before = TempStore.notifyTeamChanges.value;
    TempStore.notifyTeamChanges.value = on;
    NotificationService.refreshInbox();
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'notifyTeamChanges': on,
      }, SetOptions(merge: true));
    } catch (e) {
      TempStore.notifyTeamChanges.value = before;
      NotificationService.refreshInbox();
      rethrow;
    }
  }

  /// 로그아웃 (25 마이페이지)
  ///
  /// 1. Firebase · Google 로그아웃 → 다음 로그인 때 계정 선택 창이 다시 뜬다.
  ///    (로그아웃되면 TeamService가 알아서 팀 목록 실시간 구독을 끈다)
  /// 2. 앱이 기억해 둔 내 정보 복사본과 팀 안 데이터를 비운다.
  ///
  /// ⚠️ Firestore에 저장된 내 정보·팀은 지우지 않는다. (탈퇴가 아니라 로그아웃이므로)
  static Future<void> signOut() async {
    // 이 기기 알림 토큰을 내 문서에서 먼저 지운다 (로그아웃 뒤에는 권한이 없어 못 지움)
    // 인터넷이 느려도 로그아웃이 멈추지 않게 최대 5초만 기다린다.
    await NotificationService.clearMyToken()
        .timeout(const Duration(seconds: 5), onTimeout: () {});
    await _auth.signOut();
    try {
      await _initializeGoogleSignIn(); // Google 로그아웃 전에 초기화가 필요하다
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      // Google 쪽 로그아웃이 실패해도 Firebase 로그아웃은 이미 끝났으니 계속 진행
      debugPrint('Google 로그아웃 오류: $e');
    }
    TempStore.clear();
    TeamStore.reset();
  }
}
