import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../router/routes.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/validators.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 02 회원가입 → TeamA+ 프로필 설정
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();

  bool _agreeTerms = false;
  bool _agreePrivacy = false;

  String? _nameError;
  bool _showAgreeError = false;
  bool _isLoading = false;

  bool get _agreeAll => _agreeTerms && _agreePrivacy;

  @override
  void initState() {
    super.initState();

    // Google 계정 정보를 기본값으로 가져오기
    final user = AuthService.currentUser;

    _name.text = user?.displayName ?? '';
    _email.text = user?.email ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  /// TeamA+ 프로필 등록
  Future<void> _signup() async {
    setState(() {
      _nameError = validateRequired(_name.text, '이름');
      _showAgreeError = !_agreeAll;
    });

    if (_nameError != null || _showAgreeError) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Firestore에 TeamA+ 이름 저장
      await AuthService.completeProfile(name: _name.text.trim());

      if (!mounted) return;

      // 앱 내부 임시 데이터 갱신
      TempStore.myName.value = _name.text.trim();
      TempStore.myEmail.value = _email.text.trim();

      // 처음 가입한 사람은 06 선호 역할 → 07 내 일정 → 03 팀 목록 순서로 (온보딩은 가입 직후 한 번)
      context.go(Routes.onboardingRoles);
    } catch (e) {
      debugPrint('프로필 등록 오류: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError('프로필 등록에 실패했어요.', e))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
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
                  '팀원에게 표시될 프로필을 설정해 주세요',
                  style: AppTextStyles.body14.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),

                // TeamA+ 이름: Google 이름을 기본값으로 제공
                AppInput(
                  label: '이름',
                  hint: '팀원에게 보일 이름',
                  controller: _name,
                  errorText: _nameError,
                ),

                const SizedBox(height: 14),

                // Google 이메일: 자동 입력, 수정 불가
                _EmailDisplay(controller: _email),

                const SizedBox(height: 14),

                // 약관 동의
                _TermsBox(
                  agreeTerms: _agreeTerms,
                  agreePrivacy: _agreePrivacy,
                  onAll: (v) => setState(() {
                    _agreeTerms = v;
                    _agreePrivacy = v;
                  }),
                  onTerms: (v) => setState(() {
                    _agreeTerms = v;
                  }),
                  onPrivacy: (v) => setState(() {
                    _agreePrivacy = v;
                  }),
                ),

                if (_showAgreeError && !_agreeAll) ...[
                  const SizedBox(height: 6),
                  Text(
                    '필수 약관에 동의해 주세요',
                    style: AppTextStyles.caption12.copyWith(
                      color: AppColors.alert,
                    ),
                  ),
                ],
              ],
            ),
          ),

          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: AppButton(
                label: _isLoading ? '저장 중...' : '프로필 설정 완료',
                onPressed: _isLoading ? null : _signup,
                expand: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Google 이메일 표시 (수정 불가)
class _EmailDisplay extends StatelessWidget {
  const _EmailDisplay({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Google 계정 이메일', style: AppTextStyles.caption13Medium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          readOnly: true,
          style: AppTextStyles.body15.copyWith(color: AppColors.textSecondary),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.background,
            suffixIcon: const Icon(Icons.lock_outline),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
          ),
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
          _TermRow(
            label: '(필수) 서비스 이용약관',
            value: agreeTerms,
            onChanged: onTerms,
          ),
          _TermRow(
            label: '(필수) 개인정보 수집·이용',
            value: agreePrivacy,
            onChanged: onPrivacy,
          ),
        ],
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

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
              style: AppTextStyles.body14.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          InkWell(
            onTap: () {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('약관 내용은 준비 중이에요')));
            },
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '보기',
                style: AppTextStyles.caption12.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
