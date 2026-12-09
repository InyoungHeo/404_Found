import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/temp_store.dart';
import 'package:teamaplus/utils/date_utils.dart';
import 'package:teamaplus/utils/validators.dart';

/// 입력 확인 규칙과 날짜 표시 테스트. 실행: flutter test
void main() {
  group('입력 확인', () {
    test('이메일', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('abc'), isNotNull);
      expect(validateEmail('me@school.ac.kr'), isNull);
    });

    test('새 비밀번호는 8자 이상, 영문·숫자 포함', () {
      expect(validateNewPassword('abc123'), isNotNull); // 짧음
      expect(validateNewPassword('abcdefgh'), isNotNull); // 숫자 없음
      expect(validateNewPassword('12345678'), isNotNull); // 영문 없음
      expect(validateNewPassword('abcd1234'), isNull);
    });

    test('비밀번호 확인', () {
      expect(validatePasswordConfirm('abcd1234', 'abcd1235'), isNotNull);
      expect(validatePasswordConfirm('abcd1234', 'abcd1234'), isNull);
    });

    test('초대 코드는 영문·숫자 6자리 (소문자도 허용)', () {
      expect(validateInviteCode('A7K2Q'), isNotNull);
      expect(validateInviteCode('A7K2Q9!'), isNotNull);
      expect(validateInviteCode('a7k2q9'), isNull);
    });
  });

  group('날짜 표시', () {
    final today = DateTime(2026, 10, 21);

    test('D-day 표시', () {
      expect(dDayLabel(DateTime(2026, 12, 11), today: today), 'D-51');
      expect(dDayLabel(DateTime(2026, 10, 21, 23, 59), today: today), 'D-day');
      expect(dDayLabel(DateTime(2026, 10, 18), today: today), 'D+3');
    });

    test('월/일 (요일)', () {
      expect(formatMonthDayWeekday(DateTime(2026, 12, 11)), '12/11 (금)');
      expect(formatMonthDayWeekday(today), '10/21 (수)');
    });
  });

  test('초대 코드는 헷갈리는 글자(0, O, 1, I) 없이 6자리', () {
    final code = TempStore.generateInviteCode(Random(1));
    expect(code.length, 6);
    expect(RegExp(r'[0O1I]').hasMatch(code), isFalse);
  });
}
