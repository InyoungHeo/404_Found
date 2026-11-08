import 'package:flutter/material.dart';

/// 앱에서 쓰는 모든 색.
///
/// 피그마 Design System 페이지의 색 변수(TEAMA+ Color)와 이름·값이 같다.
/// 색을 바꾸고 싶으면 화면 파일이 아니라 **이 파일만** 고치면 앱 전체에 반영된다.
class AppColors {
  AppColors._(); // 객체를 만들지 않고 AppColors.primary 처럼 바로 쓴다.

  // ── brand: 브랜드 색 ──
  /// 남색. 주요 버튼, 선택된 탭, 강조 숫자 (brand/primary)
  static const Color primary = Color(0xFF0D1B3E);

  /// 진청. 보조 강조, 링크 글자 (brand/secondary)
  static const Color secondary = Color(0xFF274C77);

  /// 연한 남색. 배지 배경, 아바타 배경 (brand/surface)
  static const Color surface = Color(0xFFD9E1F2);

  /// 화면 전체 배경 (brand/background)
  static const Color background = Color(0xFFF7F9FF);

  /// 아주 연한 남색. 보조 버튼, 안내 박스 배경 (brand/tint)
  static const Color tint = Color(0xFFEEF2FA);

  /// 연파랑. 차트·점 등 세 번째 색 (brand/plus)
  static const Color plus = Color(0xFF9DB6DE);

  // ── base ──
  /// 흰색. 카드 배경 (base/white)
  static const Color white = Color(0xFFFFFFFF);

  // ── text: 글자 색 ──
  /// 기본 글자 (text/primary)
  static const Color textPrimary = Color(0xFF0D1B3E);

  /// 설명 글자 (text/secondary)
  static const Color textSecondary = Color(0xFF4A5875);

  /// 흐린 글자, 입력칸 힌트 (text/tertiary)
  static const Color textTertiary = Color(0xFF667189);

  /// 남색 배경 위 흰 글자 (text/on-primary)
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  /// 남색 배경 위 흐린 글자 (text/on-primary-sub)
  static const Color textOnPrimarySub = Color(0xFFC9D5EA);

  // ── border: 테두리 ──
  /// 카드·구분선 기본 테두리 (border/default)
  static const Color border = Color(0xFFE3E8F2);

  /// 입력칸·체크 동그라미처럼 진한 테두리 (border/strong)
  static const Color borderStrong = Color(0xFFC4CEE0);

  // ── status: 상태 ──
  /// 주의·지연·팀 일정 강조 빨강 (status/alert)
  static const Color alert = Color(0xFFB4432B);

  /// 주의 배경 (status/alert-bg)
  static const Color alertBg = Color(0xFFFCEEEA);

  // ── 팀원 구분 색 (달력 점, 차트) ──
  /// 순서대로 나, 팀원 B, 팀원 C … 에게 쓰는 색.
  static const List<Color> members = [primary, secondary, plus];
}
