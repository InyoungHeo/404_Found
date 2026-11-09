import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';
import 'auth_widgets.dart';

/// 02 회원가입 (피그마 화면 02)
///
/// 지금은 화면과 입력 확인까지만 동작한다.
/// TODO(묶음 B): 가입하기 → Firebase 계정 만들기 + users 문서 저장, 중복 확인 → 실제 확인
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _agreeTerms = false; // (필수) 서비스 이용약관
  bool _agreePrivacy = false; // (필수) 개인정보 수집·이용

  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  bool _showAgreeError = false;

  bool get _agreeAll => _agreeTerms && _agreePrivacy;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _checkDuplicate() {
    final error = validateEmail(_email.text);
    setState(() => _emailError = error);
    if (error != null) return;
    // TODO(묶음 B): Firebase에서 이미 가입한 이메일인지 확인
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('중복 확인은 Firebase 연결 후에 동작해요')),
    );
  }

  void _signup() {
    setState(() {
      _nameError = validateRequired(_name.text, '이름');
      _emailError = validateEmail(_email.text);
      _passwordError = validateNewPassword(_password.text);
      _confirmError = validatePasswordConfirm(_password.text, _confirm.text);
      _showAgreeError = !_agreeAll;
    });
    final hasError = _nameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _confirmError != null ||
        _showAgreeError;
    if (hasError) return;

    // TODO(묶음 B): Firebase 계정 만들기
    TempStore.myName.value = _name.text.trim();
    TempStore.myEmail.value = _email.text.trim();
    context.go(Routes.onboardingRoles);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text('반가워요!\nTeamA+을 시작해요', style: AppTextStyles.display28),
                const SizedBox(height: 6),
                Text(
                  '학교 이메일로 가입하면 팀원을 찾기 쉬워요',
                  style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                AppInput(
                  label: '이름',
                  hint: '팀원에게 보일 이름',
                  controller: _name,
                  errorText: _nameError,
                ),
                const SizedBox(height: 14),
                _EmailWithCheck(
                  controller: _email,
                  errorText: _emailError,
                  onCheck: _checkDuplicate,
                ),
                const SizedBox(height: 14),
                AppInput(
                  label: '비밀번호',
                  hint: '8자 이상, 영문·숫자 포함',
                  controller: _password,
                  obscureText: true,
                  errorText: _passwordError,
                ),
                const SizedBox(height: 14),
                AppInput(
                  label: '비밀번호 확인',
                  hint: '한 번 더 입력해 주세요',
                  controller: _confirm,
                  obscureText: true,
                  errorText: _confirmError,
                ),
                const SizedBox(height: 14),
                _TermsBox(
                  agreeTerms: _agreeTerms,
                  agreePrivacy: _agreePrivacy,
                  onAll: (v) => setState(() {
                    _agreeTerms = v;
                    _agreePrivacy = v;
                  }),
                  onTerms: (v) => setState(() => _agreeTerms = v),
                  onPrivacy: (v) => setState(() => _agreePrivacy = v),
                ),
                if (_showAgreeError && !_agreeAll) ...[
                  const SizedBox(height: 6),
                  Text(
                    '필수 약관에 동의해 주세요',
                    style: AppTextStyles.caption12.copyWith(color: AppColors.alert),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                children: [
                  AppButton(label: '가입하기', onPressed: _signup, expand: true),
                  const SizedBox(height: AppSpacing.gap),
                  AuthBottomLink(
                    question: '이미 계정이 있나요?',
                    action: '로그인',
                    onTap: () => context.pop(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 이메일 입력칸 + 오른쪽 "중복 확인" 버튼
class _EmailWithCheck extends StatelessWidget {
  const _EmailWithCheck({
    required this.controller,
    required this.errorText,
    required this.onCheck,
  });

  final TextEditingController controller;
  final String? errorText;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('이메일', style: AppTextStyles.caption13Medium),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                style: AppTextStyles.body15,
                decoration: InputDecoration(
                  hintText: 'example@school.ac.kr',
                  errorText: errorText,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(AppRadius.input),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onCheck,
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  child: Text('중복 확인', style: AppTextStyles.caption13Medium),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 약관 동의 상자: 전체 동의 + 필수 항목 2개
class _TermsBox extends StatelessWidget {
  const _TermsBox({
    required this.agreeTerms,
    required this.agreePrivacy,
    required this.onAll,
    required this.onTerms,
    required this.onPrivacy,
  });

  final bool agreeTerms;
  final bool agreePrivacy;
  final ValueChanged<bool> onAll;
  final ValueChanged<bool> onTerms;
  final ValueChanged<bool> onPrivacy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                AppCheckbox(
                  value: agreeTerms && agreePrivacy,
                  onChanged: onAll,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text('전체 동의', style: AppTextStyles.body14Medium),
              ],
            ),
          ),
          const Divider(),
          _TermRow(label: '(필수) 서비스 이용약관', value: agreeTerms, onChanged: onTerms),
          _TermRow(label: '(필수) 개인정보 수집·이용', value: agreePrivacy, onChanged: onPrivacy),
        ],
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          AppCheckbox(value: value, onChanged: onChanged),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
            ),
          ),
          InkWell(
            // TODO: 약관 내용 화면 (필요하면 추가)
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('약관 내용은 준비 중이에요')),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '보기',
                style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
