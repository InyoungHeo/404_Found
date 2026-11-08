import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/theme/app_colors.dart';

/// 기본 테스트.
///
/// 화면을 띄우는 테스트는 글꼴을 인터넷에서 받아야 해서 여기서는 하지 않는다.
/// 계산 로직(마감 준수율, 점수 등)을 만들면 그 테스트를 이 폴더에 추가한다.
void main() {
  test('피그마 색 값이 그대로 들어 있다', () {
    expect(AppColors.primary.toARGB32(), 0xFF0D1B3E);
    expect(AppColors.alert.toARGB32(), 0xFFB4432B);
    expect(AppColors.members.length, 3);
  });
}
