import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';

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
  static Future<UserCredential?> signInWithGoogle() async {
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

  /// 로그아웃
  static Future<void> signOut() async {
    await _auth.signOut();
    await GoogleSignIn.instance.signOut();
  }
}
