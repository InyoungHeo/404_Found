import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

/// 오류 안내 문구 — "무엇을 못 했는지" + "왜 그런지 · 어떻게 하면 되는지"
///
/// 예전에는 원인과 상관없이 "다시 시도해 주세요"만 보여 줬다.
/// 이제 오류 종류를 보고 인터넷 문제 · 권한 문제 · 이미 지워짐 · 로그인 풀림 등을 나눠 알려 준다.
///
/// 사용 예: `_snack(friendlyError('일정을 저장하지 못했어요.', e));`
///   → "일정을 저장하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요."
String friendlyError(String what, Object error) => '$what ${errorReason(error)}';

/// 오류 종류별 이유·해결 방법 한 문장
String errorReason(Object error) {
  // 인터넷이 끊겼거나 너무 오래 걸릴 때
  if (error is SocketException || error is TimeoutException) {
    return _network;
  }

  // 로그인 정보가 없을 때 (서비스들이 StateError('로그인이 필요해요')를 던진다)
  if (error is StateError && error.message.contains('로그인')) {
    return _login;
  }

  // Firebase(Firestore · Storage · Auth) 오류는 code로 원인을 알 수 있다
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable': // Firestore: 서버에 연결 못 함
      case 'deadline-exceeded': // Firestore: 시간 초과
      case 'network-request-failed': // Auth: 인터넷 문제
      case 'retry-limit-exceeded': // Storage: 여러 번 다시 해도 실패
        return _network;
      case 'permission-denied': // Firestore: 보안 규칙이 막음
      case 'unauthorized': // Storage: 보안 규칙이 막음
        return '권한이 없어요. 이 팀의 팀원인지, 내가 만든 것인지 확인해 주세요.';
      case 'unauthenticated':
      case 'user-token-expired':
        return _login;
      case 'invalid-credential': // Auth: 기기에 남은 Google 로그인 정보가 만료됨 (한 번 다시 시도해도 실패한 경우)
        return '로그인 정보가 만료됐어요. 잠시 후 다시 시도해 주세요.';
      case 'not-found': // Firestore: 문서가 없음
      case 'object-not-found': // Storage: 파일이 없음
        return '이미 지워졌거나 찾을 수 없어요. 화면을 다시 열어 확인해 주세요.';
      case 'resource-exhausted':
      case 'quota-exceeded':
      case 'too-many-requests':
        return '사용량이 많아요. 잠시 후 다시 시도해 주세요.';
      case 'canceled':
        return '취소됐어요.';
    }
  }

  // 그 밖의 오류
  return '잠시 후 다시 시도해 주세요.';
}

const _network = '인터넷 연결을 확인하고 다시 시도해 주세요.';
const _login = '로그인이 풀렸어요. 다시 로그인해 주세요.';
