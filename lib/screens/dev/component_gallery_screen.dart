import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/widgets.dart';

/// 공통 부품 견본 화면 (개발 확인용).
///
/// 실제 사용자에게 보이는 화면이 아니다.
/// 테마·공통 부품이 피그마 Design System과 같게 나오는지 눈으로 확인하는 곳이다.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  // 견본에서 눌러 볼 수 있게 상태를 몇 개 둔다.
  final Set<String> _roles = {'데이터 시각화'};
  int _segment = 0;
  bool _toggle = true;
  bool _taskDone = false;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: '공통 부품 견본', showBack: false),
      bottomNavigationBar: AppTabBar(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 8, AppSpacing.screenH, 32),
        children: [
          const _Section('글자 스타일'),
          Text('Display/28 · 44%', style: AppTextStyles.display28),
          Text('Title/22 · 팀에이쁠', style: AppTextStyles.title22),
          Text('Title/18 · 이번 주', style: AppTextStyles.title18),
          Text('Heading/16 · 담당 업무', style: AppTextStyles.heading16),
          Text('Body/15 · 입력칸 글자', style: AppTextStyles.body15),
          Text('Body/14 Medium · 업무 이름', style: AppTextStyles.body14Medium),
          Text('Body/14 · 본문 글자', style: AppTextStyles.body14),
          Text('Caption/13 Medium · 안내 문구', style: AppTextStyles.caption13Medium),
          Text('Caption/12 · 보조 설명', style: AppTextStyles.caption12),
          Text('Caption/12 Strong · 배지', style: AppTextStyles.caption12Strong),
          Text('Micro/11 · 하단 탭', style: AppTextStyles.micro11),

          const _Section('색'),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Swatch('primary', AppColors.primary),
              _Swatch('secondary', AppColors.secondary),
              _Swatch('surface', AppColors.surface),
              _Swatch('tint', AppColors.tint),
              _Swatch('plus', AppColors.plus),
              _Swatch('alert', AppColors.alert),
              _Swatch('alert-bg', AppColors.alertBg),
              _Swatch('border', AppColors.borderStrong),
            ],
          ),

          const _Section('버튼'),
          AppButton(label: '저장', onPressed: () {}, expand: true),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: '취소',
                  style: AppButtonStyle.tonal,
                  onPressed: () {},
                  expand: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: '고쳐서 적용',
                  style: AppButtonStyle.outline,
                  onPressed: () {},
                  expand: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AppButton(
            label: '삭제',
            style: AppButtonStyle.danger,
            onPressed: () {},
            expand: true,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                label: '기간 추가',
                icon: Icons.add_rounded,
                size: AppButtonSize.small,
                style: AppButtonStyle.outline,
                onPressed: () {},
              ),
              AppButton(label: '참여', size: AppButtonSize.small, onPressed: () {}),
              const AppButton(label: '비활성', size: AppButtonSize.small, onPressed: null),
            ],
          ),

          const _Section('배지 · 칩 · 세그먼트'),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppBadge('팀장', tone: AppBadgeTone.navy),
              AppBadge('D-1'),
              AppBadge('의견', tone: AppBadgeTone.line),
              AppBadge('B 일정과 겹침', tone: AppBadgeTone.alert),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final role in const ['데이터 시각화', 'PPT 제작', '발표', '자료 검색·수집'])
                AppChip(
                  label: role,
                  selected: _roles.contains(role),
                  onTap: () => setState(() {
                    // 눌렀을 때 선택/해제 바꾸기
                    if (!_roles.remove(role)) _roles.add(role);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AppSegmentedControl(
            options: const ['할 일 9', '완료 7'],
            selectedIndex: _segment,
            onChanged: (i) => setState(() => _segment = i),
          ),

          const _Section('입력칸 · 토글 · 안내'),
          const AppInput(label: '이메일', hint: 'example@school.ac.kr'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text('마감 리마인드', style: AppTextStyles.body14Medium)),
              AppToggle(value: _toggle, onChanged: (v) => setState(() => _toggle = v)),
            ],
          ),
          const SizedBox(height: 8),
          const AppNotice('AI가 업무를 추천할 때 참고해요. 프로필에서 언제든 바꿀 수 있어요.'),
          const SizedBox(height: 8),
          const AppNotice('팀 일정이 팀원 B 일정과 겹쳐요', tone: AppNoticeTone.alert),

          const _Section('아바타 · AI 표시'),
          const Row(
            children: [
              AppAvatar('나'),
              SizedBox(width: 8),
              AppAvatar('B', size: AppAvatarSize.medium),
              SizedBox(width: 8),
              AppAvatar('상', size: AppAvatarSize.large),
              SizedBox(width: 16),
              AiMark(),
              SizedBox(width: 8),
              AiMark(large: true),
            ],
          ),

          const _Section('카드 · 목록 줄'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('전체 진행률', style: AppTextStyles.body14Medium),
                const SizedBox(height: 4),
                Text('44%', style: AppTextStyles.display28),
                Text(
                  '업무 16개 중 7개 완료',
                  style: AppTextStyles.caption12.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          TaskRow(
            title: '자료 조사 정리',
            subtitle: '담당 나 · 과제물 없음',
            dueLabel: _taskDone ? '되돌리기' : '오늘',
            done: _taskDone,
            onToggle: () => setState(() => _taskDone = !_taskDone),
          ),
          const SizedBox(height: AppSpacing.gap),
          LinkRow(
            icon: Icons.description_outlined,
            title: '과제물',
            subtitle: '보고서_v2.pdf · 최신',
            onTap: () {},
          ),
          const SizedBox(height: AppSpacing.gap),
          AiSuggestionCard(
            text: '나에게 업무가 몰려 있어요. [자료 조사 정리]를 팀원 B에게 넘길까요?',
            onTap: () {},
          ),
        ],
      ),
    );
  }
}

/// 견본 화면의 구역 제목
class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section, bottom: 12),
      child: Text(title, style: AppTextStyles.heading16),
    );
  }
}

/// 색 견본 한 칸
class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadius.small),
            border: Border.all(color: AppColors.border),
          ),
        ),
        const SizedBox(height: 4),
        Text(name, style: AppTextStyles.micro11.copyWith(color: AppColors.textTertiary)),
      ],
    );
  }
}
