import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../data/temp_store.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/schedule_service.dart';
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
/// 칠한 칸·기간은 ScheduleService가 users/{uid}와 팀별 members 문서에 저장한다.
class OnboardingScheduleScreen extends StatefulWidget {
  const OnboardingScheduleScreen({
    super.key,
    this.goHomeAfter = false,
    this.editMode = false,
  });

  /// true: 25 마이페이지 내 일정 "수정"으로 들어온 경우 — 저장하면 마이페이지로 돌아간다
  final bool editMode;

  /// true: 06-1(팀 참여)에서 왔을 때 — 끝나면 08 팀 홈으로
  /// false: 회원가입 온보딩일 때 — 끝나면 03 팀 목록으로
  final bool goHomeAfter;

  @override
  State<OnboardingScheduleScreen> createState() =>
      _OnboardingScheduleScreenState();
}

class _OnboardingScheduleScreenState extends State<OnboardingScheduleScreen> {
  late Map<int, String> _cells = {...TempStore.myWeeklyCells.value};
  late List<Event> _periods = [...TempStore.myPeriods.value];

  /// 지금 칠할 종류: '수업', '알바', 또는 기타 일정 이름
  String _brush = WeeklyScheduleGrid.kindClass;

  /// 기타 일정 이름 (기타를 한 번 고르면 기억해 둔다)
  String? _otherName;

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
          ownerId: TeamStore.myUid,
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
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('추가'),
          ),
        ],
      ),
    );
  }

  /// 기타를 누르면 이름 입력 창(07-1)을 띄우고, 확인하면 그 이름으로 칠한다.
  Future<void> _pickOther() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true, // 키보드가 올라와도 창이 가려지지 않게
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (context) => _OtherNameSheet(initial: _otherName),
    );
    if (name == null || name.isEmpty || !mounted) return;
    setState(() {
      _otherName = name;
      _brush = name;
    });
  }

  /// 다 끝난 뒤(또는 나중에 할게요) 갈 화면
  String get _nextRoute => widget.goHomeAfter ? Routes.home : Routes.teams;

  void _finish() {
    TempStore.myWeeklyCells.value = _cells;
    TempStore.myPeriods.value = _periods;
    // 입력한 내 일정을 달력·겹침 계산에 반영
    TeamStore.syncMySchedule();
    // Firestore에 저장 (users/{나} + 내가 속한 팀들의 members/{나}).
    // 화면은 기다리지 않고 넘어가고, 실패하면 안내만 띄운다.
    final messenger = ScaffoldMessenger.of(context);
    ScheduleService.saveMySchedule().catchError((Object e) {
      debugPrint('내 일정 저장 오류: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('내 일정을 저장하지 못했어요. 인터넷 연결을 확인해 주세요.')),
      );
    });
    if (widget.editMode) {
      context.pop();
    } else {
      context.go(_nextRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondary = AppTextStyles.caption12.copyWith(
      color: AppColors.textSecondary,
    );

    return Scaffold(
      appBar: widget.editMode
          ? const AppTopBar(title: '내 일정 수정')
          : AppTopBar(
              actionText: '나중에 할게요',
              onAction: () => context.go(_nextRoute),
            ),
      body: Column(
        children: [
          if (!widget.editMode) const OnboardingProgress(step: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              children: [
                OnboardingTitle(
                  stepLabel: widget.editMode ? null : '2 / 2 · 선택', // 25에서 수정할 때는 숨김
                  title: '내 일정을 알려주세요',
                  subtitle: '팀 일정을 잡을 때 이 시간은 피해서 잡아요',
                ),
                const SizedBox(height: AppSpacing.gap),
                Text('매주 반복 일정', style: AppTextStyles.heading16),
                const SizedBox(height: AppSpacing.gap),
                Text(
                  '아래에서 종류를 고르고 칸을 끌어서 칠해요\n칠한 칸에서 시작하면 지워져요',
                  style: secondary,
                ),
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
                            style: AppTextStyles.micro11.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                WeeklyScheduleGrid(
                  cells: _cells,
                  brush: _brush,
                  onChanged: (cells) => setState(() => _cells = cells),
                ),
                const SizedBox(height: AppSpacing.gap),
                // 칠할 종류 고르기 (수업 / 알바 / 기타)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '칠할 종류',
                      style: AppTextStyles.caption13Medium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    _BrushChip(
                      label: WeeklyScheduleGrid.kindClass,
                      selected: _brush == WeeklyScheduleGrid.kindClass,
                      onTap: () =>
                          setState(() => _brush = WeeklyScheduleGrid.kindClass),
                    ),
                    _BrushChip(
                      label: WeeklyScheduleGrid.kindJob,
                      selected: _brush == WeeklyScheduleGrid.kindJob,
                      onTap: () =>
                          setState(() => _brush = WeeklyScheduleGrid.kindJob),
                    ),
                    _BrushChip(
                      label: _otherName == null ? '기타' : '기타: $_otherName',
                      colorKey: '기타',
                      selected:
                          _brush != WeeklyScheduleGrid.kindClass &&
                          _brush != WeeklyScheduleGrid.kindJob,
                      onTap: _pickOther,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.gap),
                const Divider(),
                const SizedBox(height: AppSpacing.gap),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '시험기간 · 특정 날짜',
                        style: AppTextStyles.heading16,
                      ),
                    ),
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
                            () => _periods = _periods
                                .where((e) => e.id != p.id)
                                .toList(),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.gap),
                Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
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
              child: AppButton(
                label: widget.editMode ? '저장' : '완료하고 팀 홈으로',
                onPressed: _finish,
                expand: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 칠할 종류 버튼: 색 네모 + 이름. 고르면 남색 테두리 + 연한 배경.
class _BrushChip extends StatelessWidget {
  const _BrushChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorKey,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 색을 정할 때 쓸 이름 (없으면 label). 기타는 이름이 달라도 같은 색.
  final String? colorKey;

  @override
  Widget build(BuildContext context) {
    final (swatch, _) = WeeklyScheduleGrid.colorsFor(colorKey ?? label);
    final radius = BorderRadius.circular(18);
    return Material(
      color: selected ? AppColors.tint : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.borderStrong,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.only(left: 12, right: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: swatch,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: selected
                    ? AppTextStyles.caption12Strong
                    : AppTextStyles.caption13Medium.copyWith(
                        color: AppColors.textSecondary,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 07-1 기타 일정 이름 입력 창 (아래에서 올라옴)
class _OtherNameSheet extends StatefulWidget {
  const _OtherNameSheet({this.initial});

  final String? initial;

  @override
  State<_OtherNameSheet> createState() => _OtherNameSheetState();
}

class _OtherNameSheetState extends State<_OtherNameSheet> {
  late final _name = TextEditingController(text: widget.initial ?? '');
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _confirm() {
    final value = _name.text.trim();
    if (value.isEmpty) {
      setState(() => _error = '이름을 입력해 주세요');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    // 키보드 높이만큼 아래 여백을 줘서 창이 키보드 위로 올라오게 한다.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 34 + keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('기타 일정 이름', style: AppTextStyles.title18),
          const SizedBox(height: 4),
          Text(
            '이 이름으로 계속 칠해져요',
            style: AppTextStyles.body14.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          AppInput(
            label: '이름',
            hint: '예: 스터디, 동아리',
            controller: _name,
            errorText: _error,
          ),
          const SizedBox(height: 16),
          Text(
            '이름은 나만 보여요. 팀원에게는 "내용 비공개"로 보여요.',
            style: AppTextStyles.caption12.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              AppButton(
                label: '취소',
                style: AppButtonStyle.tonal,
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: '확인',
                  onPressed: _confirm,
                  expand: true,
                ),
              ),
            ],
          ),
        ],
      ),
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
            style: AppTextStyles.caption12.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: '삭제',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.close_rounded,
              size: 16,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
