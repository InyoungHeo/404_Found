/// 입력값 확인 규칙 모음.
///
/// 로그인(01), 회원가입(02), 팀 만들기(04), 초대 코드(03·05)에서 쓴다.
/// 각 함수는 문제가 있으면 화면에 보여 줄 문구를, 괜찮으면 null을 돌려준다.
library;

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _hasLetter = RegExp(r'[A-Za-z]');
final RegExp _hasDigit = RegExp(r'[0-9]');
final RegExp _inviteCodePattern = RegExp(r'^[A-Z0-9]{6}$');

/// 이메일 형식 확인
String? validateEmail(String value) {
  final v = value.trim();
  if (v.isEmpty) return '이메일을 입력해 주세요';
  if (!_emailPattern.hasMatch(v)) return '이메일 형식이 아니에요';
  return null;
}

/// 로그인용 비밀번호 확인 (비어 있는지만)
String? validateLoginPassword(String value) {
  if (value.isEmpty) return '비밀번호를 입력해 주세요';
  return null;
}

/// 회원가입용 비밀번호 규칙: 8자 이상, 영문·숫자 포함
String? validateNewPassword(String value) {
  if (value.length < 8) return '8자 이상 입력해 주세요';
  if (!_hasLetter.hasMatch(value) || !_hasDigit.hasMatch(value)) {
    return '영문과 숫자를 함께 넣어 주세요';
  }
  return null;
}

/// 비밀번호 확인 칸이 같은지
String? validatePasswordConfirm(String password, String confirm) {
  if (confirm.isEmpty) return '한 번 더 입력해 주세요';
  if (password != confirm) return '비밀번호가 서로 달라요';
  return null;
}

/// 비어 있으면 안 되는 칸 (이름, 팀 이름 등)
String? validateRequired(String value, String fieldName) {
  if (value.trim().isEmpty) return '$fieldName을(를) 입력해 주세요';
  return null;
}

/// 초대 코드: 영문 대문자·숫자 6자리 (소문자로 넣어도 대문자로 바꿔서 확인)
String? validateInviteCode(String value) {
  final v = value.trim().toUpperCase();
  if (v.isEmpty) return '초대 코드를 입력해 주세요';
  if (!_inviteCodePattern.hasMatch(v)) return '영문·숫자 6자리예요';
  return null;
}
