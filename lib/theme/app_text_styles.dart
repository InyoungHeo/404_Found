import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// 앱에서 쓰는 글자 스타일 11가지.
///
/// 피그마 Design System의 텍스트 스타일과 이름·크기·굵기·줄 간격이 같다.
/// 글꼴은 Noto Sans KR (피그마와 동일).
///
/// 사용 예: `Text('팀 홈', style: AppTextStyles.title22)`
/// 색만 바꾸고 싶을 때: `AppTextStyles.body14.copyWith(color: AppColors.textTertiary)`
class AppTextStyles {
  AppTextStyles._();

  /// 피그마 값(글자 크기, 줄 높이 px, 굵기)으로 Flutter 글자 스타일을 만든다.
  /// - Flutter의 height는 "줄 높이 ÷ 글자 크기" 비율이다.
  /// - 자간은 피그마에서 -1% → 글자 크기 × -0.01.
  static TextStyle _style(double size, double lineHeight, FontWeight weight) {
    return GoogleFonts.notoSansKr(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: size * -0.01,
      color: AppColors.textPrimary,
    );
  }

  /// Display/28 · Bold — 큰 숫자 (진행률 44% 등)
  static TextStyle get display28 => _style(28, 38, FontWeight.w700);

  /// Title/22 · Bold — 화면 큰 제목
  static TextStyle get title22 => _style(22, 30, FontWeight.w700);

  /// Title/18 · Bold — 카드 제목
  static TextStyle get title18 => _style(18, 26, FontWeight.w700);

  /// Heading/16 · Bold — 섹션 제목, 앱 바 제목, 큰 버튼 글자
  static TextStyle get heading16 => _style(16, 24, FontWeight.w700);

  /// Body/15 · Regular — 입력칸 글자
  static TextStyle get body15 => _style(15, 22, FontWeight.w400);

  /// Body/14 Medium · Medium — 목록 제목
  static TextStyle get body14Medium => _style(14, 20, FontWeight.w500);

  /// Body/14 · Regular — 본문
  static TextStyle get body14 => _style(14, 20, FontWeight.w400);

  /// Caption/13 Medium · Medium — 작은 버튼, 칩, 라벨, 안내 문구
  static TextStyle get caption13Medium => _style(13, 18, FontWeight.w500);

  /// Caption/12 · Regular — 보조 설명
  static TextStyle get caption12 => _style(12, 16, FontWeight.w400);

  /// Caption/12 Strong · Bold — 배지 글자
  static TextStyle get caption12Strong => _style(12, 16, FontWeight.w700);

  /// Micro/11 · Medium — 하단 탭 글자, 아주 작은 표시
  static TextStyle get micro11 => _style(11, 14, FontWeight.w500);
}
