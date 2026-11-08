import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';
import 'onboarding_widgets.dart';

/// 06 온보딩 · 선호 역할 (피그마 화면 06)
///
/// 팀플에서 맡고 싶은 역할을 칩으로 고른다. AI 업무 추천에 참고된다.
/// 마이페이지(25)의 "선호 역할 수정"에서도 이 화면을 연다.
/// TODO(묶음 B): 고른 역할을 Firestore users/{uid}.preferredRoles 에 저장
class OnboardingRolesScreen extends StatefulWidget {
  const OnboardingRolesScreen({super.key});

  /// 역할 묶음 (피그마 06과 같은 순서)
  static const Map<String, List<String>> roleGroups = {
    '기획 · 관리': ['주제 기획', '일정 관리', '팀장 · 리더', '회의 진행 · 기록'],
    '조사 · 분석': ['자료조사', '설문 · 인터뷰', '통계 · 시각화', '데이터 분석', '데이터 수집 및 전처리'],
    '문서 · 제작': ['보고서 작성', 'PPT 제작', '디자인 · UI', '영상 편집'],
    '개발': ['프론트엔드', '백엔드 · DB', '앱 개발', 'AI · 모델링'],
    '발표 · 소통': ['발표', '질의응답', '교수님 · 외부 연락'],
  };

  @override
  State<OnboardingRolesScreen> createState() => _OnboardingRolesScreenState();
}

class _OnboardingRolesScreenState extends State<OnboardingRolesScreen> {
  // 이미 골라 둔 역할이 있으면 그대로 보여 준다 (마이페이지에서 수정할 때)
  late final Set<String> _selected = {...TempStore.myRoles.value};

  void _toggle(String role) {
    setState(() {
      if (!_selected.remove(role)) _selected.add(role);
    });
  }

  void _next() {
    TempStore.myRoles.value = _selected.toList();
    context.push(Routes.onboardingSchedule);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        actionText: '건너뛰기',
        onAction: () => context.push(Routes.onboardingSchedule),
      ),
      body: Column(
        children: [
          const OnboardingProgress(step: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              children: [
                OnboardingTitle(
                  stepLabel: '1 / 2 · 선택',
                  title: '팀플에서 주로 맡고 싶은\n역할은 뭔가요?',
                  subtitle: '여러 개 골라도 돼요 · 선택 ${_selected.length}개',
                ),
                for (final group in OnboardingRolesScreen.roleGroups.entries) ...[
                  const SizedBox(height: 16),
                  Text(
                    group.key,
                    style: AppTextStyles.caption13Medium.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final role in group.value)
                        AppChip(
                          label: role,
                          selected: _selected.contains(role),
                          onTap: () => _toggle(role),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                const AppNotice('AI가 업무를 추천할 때 참고만 해요. 실력 점수가 아니고, 프로필에서 언제든 바꿀 수 있어요.'),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: AppButton(label: '다음', onPressed: _next, expand: true),
            ),
          ),
        ],
      ),
    );
  }
}
