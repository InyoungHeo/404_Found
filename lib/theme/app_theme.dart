import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

/// 앱 전체 테마.
///
/// Flutter 기본 위젯(Scaffold, TextField, SnackBar 등)이
/// 피그마 색·글꼴로 나오도록 한 곳에서 설정한다.
/// 우리가 직접 만든 공통 부품(lib/widgets)은 AppColors·AppTextStyles를 직접 쓴다.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    // Flutter 기본 글자 스타일 자리에 우리 글자 스타일을 넣는다.
    final textTheme = TextTheme(
      displaySmall: AppTextStyles.display28,
      headlineSmall: AppTextStyles.title22,
      titleLarge: AppTextStyles.title18,
      titleMedium: AppTextStyles.heading16,
      titleSmall: AppTextStyles.body14Medium,
      bodyLarge: AppTextStyles.body15,
      bodyMedium: AppTextStyles.body14,
      bodySmall: AppTextStyles.caption12,
      labelLarge: AppTextStyles.caption13Medium,
      labelMedium: AppTextStyles.caption12Strong,
      labelSmall: AppTextStyles.micro11,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.textOnPrimary,
        secondary: AppColors.secondary,
        onSecondary: AppColors.textOnPrimary,
        surface: AppColors.white,
        onSurface: AppColors.textPrimary,
        error: AppColors.alert,
        onError: AppColors.textOnPrimary,
        outline: AppColors.borderStrong,
      ),
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      // 화면 위쪽 제목 줄 (우리는 대부분 AppTopBar를 쓰지만 기본값도 맞춰 둔다)
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: AppTextStyles.heading16,
      ),
      // 구분선
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      // 입력칸 기본 모양 (AppInput 부품이 이 모양을 그대로 쓴다)
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.white,
        hintStyle: AppTextStyles.body15.copyWith(color: AppColors.textTertiary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.alert),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.alert, width: 1.5),
        ),
      ),
      // 아래에서 잠깐 뜨는 안내 메시지
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.primary,
        contentTextStyle:
            AppTextStyles.caption13Medium.copyWith(color: AppColors.textOnPrimary),
        behavior: SnackBarBehavior.floating,
      ),
      // 커서·선택 색
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
      ),
    );
  }
}
