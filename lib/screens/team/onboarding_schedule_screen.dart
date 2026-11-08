import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import 'onboarding_widgets.dart';

/// 07 온보딩 · 내 일정 (피그마 화면 07)
///
/// - 매주 반복 일정: 시간표 칸을 끌어서 칠한다 (WeeklyScheduleGrid)
/// - 시험기간 · 특정 날짜: 기간을 골라 이름을 붙여 추가한다
/// 팀원에게는 "내용 비공개" 일정으로 보인다.
/// TODO(묶음 B): 칠한 칸·기간을 Firestore events(개인 일정)로 저장
class OnboardingScheduleScreen extends StatefulWidget {
  const OnboardingScheduleScreen({super.key});

  @override
  State<OnboardingScheduleScreen> createState() => _OnboardingScheduleScreenState();
}

class _OnboardingScheduleScreenState extends State<OnboardingScheduleScreen> {
  late Set<int> _cells = {...TempStore.myWeeklyCells.value};
  late List<Event> _periods = [...TempStore.myPeriods.value];

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  Future<void> _addPeriod() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (range == null || !mounted) return;

    final name = await _askName();
    if (name == null || name.isEmpty || !mounted) return;

    setState(() {
      _periods = [
        ..._periods,
        Event(
          id: 'period-${DateTime.now().millisecondsSinceEpoch}',
          title: name,
          type: EventType.personal,
          ownerId: 'me',
          startAt: range.start,
          endAt: range.end,
          allDay: true,
        ),
      ];
    });
  }

  /// 기간 이름 묻기 (예: 중간고사, MT)
  Future<String?> _askName() {
    final controller = TextEditingController(text: '시험기간');
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('기간 이름', style: AppTextStyles.heading16),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: AppTextStyles.body15,
          decoration: const InputDecoration(hintText: '예: 중간고사, MT'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('추가'),
          ),
        ],
      ),
    );
  }

  void _finish() {
    TempStore.myWeeklyCells.value = _cells;
    TempStore.myPeriods.value = _periods;
    context.go(Routes.teams);
  }

  @override
  Widget build(BuildContext context) {
    final secondary = AppTextStyles.caption12.copyWith(color: AppColors.textSecondary);

    return Scaffold(
      appBar: AppTopBar(
        actionText: '나중에 할게요',
        onAction: () => context.go(Routes.teams),
      ),
      body: Column(
        children: [
          const OnboardingProgress(step: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              children: [
                const OnboardingTitle(
                  stepLabel: '2 / 2 · 선택',
                  title: '내 일정을 알려주세요',
                  subtitle: '팀 일정을 잡을 때 이 시간은 피해서 잡아요',
                ),
                const SizedBox(height: AppSpacing.gap),
                Text('매주 반복 일정', style: AppTextStyles.heading16),
                const SizedBox(height: AppSpacing.gap),
                Text('칸을 드래그해서 일정을 칠해요', style: secondary),
                const SizedBox(height: AppSpacing.gap),
                // 요일 머리글 (왼쪽 32는 시각 글자 칸)
                Padding(
                  padding: const EdgeInsets.only(left: 32),
                  child: Row(
                    children: [
                      for (final d in _weekdays)
                        Expanded(
                          child: Text(
                            d,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.micro11.copyWith(color: AppColors.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                WeeklyScheduleGrid(
                  cells: _cells,
                  onChanged: (cells) => setState(() => _cells = cells),
                ),
                const SizedBox(height: AppSpacing.gap),
                const _Legend(),
                const SizedBox(height: AppSpacing.gap),
                const Divider(),
                const SizedBox(height: AppSpacing.gap),
                Row(
                  children: [
                    Expanded(child: Text('시험기간 · 특정 날짜', style: AppTextStyles.heading16)),
                    AppButton(
                      label: '기간 추가',
                      icon: Icons.add_rounded,
                      size: AppButtonSize.small,
                      style: AppButtonStyle.outline,
                      onPressed: _addPeriod,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.gap),
                if (_periods.isEmpty)
                  Text('아직 추가한 기간이 없어요', style: secondary)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _periods)
                        _PeriodChip(
                          period: p,
                          onRemove: () => setState(
                            () => _periods = _periods.where((e) => e.id != p.id).toList(),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.gap),
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('팀원에게는 "내용 비공개" 일정으로 보여요', style: secondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: AppButton(label: '완료하고 팀 홈으로', onPressed: _finish, expand: true),
            ),
          ),
        ],
      ),
    );
  }
}

/// 범례: ■ 내 일정  □ 칠하는 중  칠한 칸을 누르면 지워져요
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.micro11.copyWith(color: AppColors.textSecondary);
    Widget swatch({required bool filled}) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: filled ? AppColors.secondary : AppColors.tint,
            borderRadius: BorderRadius.circular(3),
            border: filled ? null : Border.all(color: AppColors.secondary),
          ),
        );

    return Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          swatch(filled: true),
          const SizedBox(width: 5),
          Text('내 일정', style: style),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          swatch(filled: false),
          const SizedBox(width: 5),
          Text('칠하는 중', style: style),
        ]),
        Text(
          '칠한 칸을 누르면 지워져요',
          style: AppTextStyles.micro11.copyWith(color: AppColors.textTertiary),
        ),
      ],
    );
  }
}

/// 기간 칩: "중간고사 10/14 ~ 10/16 ✕"
class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.period, required this.onRemove});

  final Event period;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(period.title, style: AppTextStyles.caption12Strong),
          const SizedBox(width: 6),
          Text(
            formatRange(period.startAt, period.endAt),
            style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: '삭제',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}
