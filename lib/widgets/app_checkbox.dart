import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// 네모 체크박스 (회원가입 약관 동의 등).
///
/// 사용 예: `AppCheckbox(value: _agree, onChanged: (v) => setState(() => _agree = v))`
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 18,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// 네모 크기 (피그마: 전체 동의 20, 개별 18)
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      child: InkResponse(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        radius: 20,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: value ? AppColors.primary : AppColors.white,
            borderRadius: BorderRadius.circular(size >= 20 ? 6 : 5),
            border: value ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
          ),
          child: value
              ? Icon(Icons.check_rounded, size: size - 6, color: AppColors.textOnPrimary)
              : null,
        ),
      ),
    );
  }
}
