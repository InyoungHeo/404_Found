import 'package:flutter/material.dart';

import 'app_colors.dart';

/// 간격·모서리 둥글기·그림자 값.
///
/// 피그마 화면에서 자주 쓰인 값을 모아 둔 것이다.
/// 화면마다 숫자를 직접 쓰지 말고 여기 값을 쓰면 앱 전체 느낌이 맞춰진다.
class AppSpacing {
  AppSpacing._();

  /// 화면 좌우 여백 (피그마 390 폭 화면에서 내용 350 → 양쪽 20)
  static const double screenH = 20;

  /// 카드 안쪽 여백
  static const double card = 16;

  /// 카드·섹션 사이 간격
  static const double gap = 12;

  /// 큰 섹션 사이 간격
  static const double section = 24;
}

/// 모서리 둥글기.
class AppRadius {
  AppRadius._();

  /// 배지
  static const double badge = 6;

  /// 작은 버튼, 세그먼트, 아이콘 상자
  static const double small = 10;

  /// 입력칸, 안내 박스
  static const double input = 12;

  /// 큰 버튼, 목록 줄(업무 줄 등)
  static const double button = 14;

  /// 카드
  static const double card = 16;

  /// 바텀시트 위쪽
  static const double sheet = 24;
}

/// 그림자. 피그마 효과 스타일 Shadow/Card 와 같다.
class AppShadows {
  AppShadows._();

  /// 카드 그림자: 아래로 4, 흐림 16, 남색 6%
  static final List<BoxShadow> card = [
    BoxShadow(
      color: AppColors.primary.withValues(alpha: 0.06),
      offset: const Offset(0, 4),
      blurRadius: 16,
    ),
  ];
}
