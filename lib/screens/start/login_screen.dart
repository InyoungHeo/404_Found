import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';
import 'auth_widgets.dart';

/// 01 로그인 (피그마 화면 01)
///
/// 지금은 화면과 입력 확인까지만 동작한다.
/// TODO(묶음 B): 로그인 버튼 → Firebase 이메일 로그인, Google 버튼 → Google 로그인 연결
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  // 입력 오류 문구 (null이면 오류 없음)
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    // 화면이 닫힐 때 입력 컨트롤러도 정리한다.
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _login() {
    setState(() {
      _emailError = validateEmail(_email.text);
      _passwordError = validateLoginPassword(_password.text);
    });
    if (_emailError != null || _passwordError != null) return;

    // TODO(묶음 B): Firebase 로그인 성공 후 이동
    context.go(Routes.teams);
  }

  void _comingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature은(는) Firebase 연결 후에 동작해요')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ── 위쪽: 로고 + 입력칸 (키보드가 올라오면 스크롤) ──
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 0),
                children: [
                  // 로고를 길게 누르면 공통 부품 견본(개발용)으로 간다.
                  GestureDetector(
                    onLongPress: () => context.push(Routes.gallery),
                    child: const _Logo(),
                  ),
                  const SizedBox(height: 40),
                  AppInput(
                    label: '이메일',
                    hint: 'example@school.ac.kr',
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    errorText: _emailError,
                  ),
                  const SizedBox(height: 16),
                  AppInput(
                    label: '비밀번호',
                    hint: '8자 이상',
                    controller: _password,
                    obscureText: true,
                    errorText: _passwordError,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _comingSoon('비밀번호 찾기'),
                      child: Text(
                        '비밀번호를 잊었어요',
                        style: AppTextStyles.caption13Medium
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── 아래쪽: 버튼 ──
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              child: Column(
                children: [
                  AppButton(label: '로그인', onPressed: _login, expand: true),
                  const SizedBox(height: AppSpacing.gap),
                  const _OrDivider(),
                  const SizedBox(height: AppSpacing.gap),
                  _GoogleButton(onPressed: () => _comingSoon('Google 로그인')),
                  const SizedBox(height: AppSpacing.gap),
                  AuthBottomLink(
                    question: '계정이 없나요?',
                    action: '회원가입',
                    onTap: () => context.push(Routes.signup),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 남색 타일 속 + 로고, 앱 이름, 한 줄 소개
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.add_rounded, size: 40, color: AppColors.textOnPrimary),
        ),
        const SizedBox(height: 12),
        Text('TeamA+', style: AppTextStyles.display28),
        const SizedBox(height: 12),
        Text(
          '시험기간까지 챙기는 우리 팀플 매니저',
          style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// ── 또는 ── 구분선
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            '또는',
            style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Google로 로그인하기 버튼 (흰 바탕 + 진한 테두리 + G 표시)
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: const BorderSide(color: AppColors.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderStrong),
                ),
                child: Text(
                  'G',
                  style: AppTextStyles.caption12Strong.copyWith(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Text('Google로 로그인하기', style: AppTextStyles.heading16),
            ],
          ),
        ),
      ),
    );
  }
}
