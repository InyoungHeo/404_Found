import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 라벨이 위에 붙은 입력칸 (피그마 Input 컴포넌트, 높이 52).
///
/// 테두리·배경 모양은 AppTheme의 inputDecorationTheme을 그대로 쓴다.
/// 사용 예:
/// ```dart
/// AppInput(label: '이메일', hint: 'example@school.ac.kr', controller: _email)
/// AppInput(label: '비밀번호', hint: '8자 이상', obscureText: true)
/// ```
class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.obscureText = false,
    this.keyboardType,
    this.suffixIcon,
    this.maxLines = 1,
    this.onChanged,
    this.errorText,
    this.readOnly = false,
    this.onTap,
    this.maxLength,
  });

  /// 입력칸 위 작은 제목 (없으면 null)
  final String? label;

  /// 비어 있을 때 보이는 흐린 안내 글자
  final String? hint;

  /// 입력값을 읽고 쓰는 컨트롤러
  final TextEditingController? controller;

  /// 비밀번호처럼 글자를 가릴지
  final bool obscureText;

  /// 키보드 종류 (이메일, 숫자 등)
  final TextInputType? keyboardType;

  /// 오른쪽 아이콘 (예: 달력 아이콘)
  final Widget? suffixIcon;

  /// 여러 줄 입력이면 2 이상
  final int maxLines;

  final ValueChanged<String>? onChanged;

  /// 입력 오류 문구 (있으면 빨간 테두리 + 아래 문구)
  final String? errorText;

  /// 직접 입력 대신 눌러서 고르는 칸(날짜 등)이면 true
  final bool readOnly;
  final VoidCallback? onTap;

  /// 최대 글자 수 (있으면 더 못 쓰게 막고, 오른쪽 아래에 "0 / 1000"처럼 글자 수를 보여 줌)
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: AppTextStyles.caption13Medium),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          maxLines: maxLines,
          onChanged: onChanged,
          readOnly: readOnly,
          onTap: onTap,
          maxLength: maxLength,
          // 글자 수 표시 모양 (피그마 10 새 업무 "0 / 1000")
          buildCounter: maxLength == null
              ? null
              : (BuildContext context,
                      {required int currentLength, required bool isFocused, required int? maxLength}) =>
                  Text(
                    '$currentLength / $maxLength',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                  ),
          style: AppTextStyles.body15,
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffixIcon,
            suffixIconColor: AppColors.textTertiary,
            errorText: errorText,
          ),
        ),
      ],
    );
  }
}
