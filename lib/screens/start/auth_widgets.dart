import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

// 로그인(01)·회원가입(02)에서 같이 쓰는 작은 부품.

/// "계정이 없나요? 회원가입" 같은 아래쪽 한 줄 링크
class AuthBottomLink extends StatelessWidget {
  const AuthBottomLink({super.key, required this.question, required this.action, required this.onTap});

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final base = AppTextStyles.body14.copyWith(color: AppColors.textSecondary);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(question, style: base),
        const SizedBox(width: 4),
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Text(
              action,
              style: AppTextStyles.body14Medium.copyWith(
                color: AppColors.textSecondary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
