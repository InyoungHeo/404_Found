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

  /// Google 로그인. 저장된 토큰이 만료돼 거절되면 연결을 끊고 한 번만 다시 시도한다.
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
          // disconnect로 남은 토큰을 지운다 (signOut만으로는 남을 수 있음)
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

  /// 다시 로그인했을 때 내 정보를 불러와 TempStore에 넣는다.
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
    // 불러온 설정으로 알림 목록을 한 번 더 거른다
    NotificationService.refreshInbox();
  }

  /// "마감 리마인드" 저장 (실패하면 원래 값으로)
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

  /// "팀 변경 · 피드백 알림" 저장 (실패하면 원래 값으로)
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

  /// 로그아웃: Firebase·Google 로그아웃 후 앱 메모리를 비운다 (Firestore 데이터는 그대로).
  static Future<void> signOut() async {
    // 이 기기 알림 토큰을 먼저 지운다 (최대 5초 기다림)
    await NotificationService.clearMyToken()
        .timeout(const Duration(seconds: 5), onTimeout: () {});
    await _auth.signOut();
    try {
      await _initializeGoogleSignIn(); // Google 로그아웃 전에 초기화가 필요하다
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      // Google 로그아웃이 실패해도 계속 진행
      debugPrint('Google 로그아웃 오류: $e');
    }
    TempStore.clear();
    TeamStore.reset();
  }
}
