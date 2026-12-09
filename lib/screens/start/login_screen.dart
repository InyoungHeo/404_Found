import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../router/routes.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';
import 'auth_widgets.dart';

/// 01 로그인 (피그마 화면 01)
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

  bool _isGoogleLoading = false;

  @override
  void dispose() {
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

    // 이메일·비밀번호 로그인은 화면만 있다 (시연은 Google 로그인으로 하기로 정함).
    // 전에는 로그인 없이 03으로 넘어가서 팀 만들기 등이 실패했다 → 이동하지 않고 안내만 한다.
    // 향후 개선: 이메일 로그인을 만들면 FirebaseAuth.signInWithEmailAndPassword로 연결
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('지금은 Google 로그인만 지원해요. 아래 "Google로 로그인하기"를 눌러 주세요.')),
    );
  }

  void _comingSoon(String feature) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('지금은 Google 로그인만 지원해요. $feature은(는) Google 계정에서 할 수 있어요.')));
  }

  /// Google 로그인
  Future<void> _signInWithGoogle() async {
    if (_isGoogleLoading) return;

    setState(() {
      _isGoogleLoading = true;
    });

    try {
      final result = await AuthService.signInWithGoogle();

      if (!mounted) return;

      // 사용자가 Google 로그인 창을 취소한 경우
      if (result == null) return;

      // 프로필 등록이 필요한 첫 로그인인지 확인
      final needsSetup = await AuthService.needsProfileSetup();

      if (!mounted) return;

      if (needsSetup) {
        // 첫 로그인 → TeamA+ 프로필 등록 화면
        context.go(Routes.signup);
      } else {
        // 기존 사용자 → Firestore에 저장된 이름·이메일·선호 역할 불러오기
        await AuthService.loadMyProfile();

        if (!mounted) return;

        // 팀 목록 화면으로 이동
        context.go(Routes.teams);
      }
    } catch (e) {
      debugPrint('Google 로그인 오류: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError('Google 로그인에 실패했어요.', e))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ── 위쪽: 로고 + 입력칸 ──
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 64, 24, 0),
                children: [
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
                        style: AppTextStyles.caption13Medium.copyWith(
                          color: AppColors.textSecondary,
                        ),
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
                  _GoogleButton(onPressed: _signInWithGoogle),
                  const SizedBox(height: AppSpacing.gap),
                  AuthBottomLink(
                    question: '계정이 없나요?',
                    action: '회원가입',
                    // 가입도 Google 로그인으로 한다. 처음 로그인한 사람은 자동으로 02 프로필 설정으로 간다.
                    // (전에는 로그인 없이 02로 가서 "프로필 등록에 실패했어요"가 떴다)
                    onTap: _signInWithGoogle,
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

/// 앱 이름, 한 줄 소개
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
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
            style: AppTextStyles.caption12.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Google로 로그인하기 버튼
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
                  style: AppTextStyles.caption12Strong.copyWith(
                    color: AppColors.textSecondary,
                  ),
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
