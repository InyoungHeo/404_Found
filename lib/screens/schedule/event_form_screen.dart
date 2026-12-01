import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/schedule_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';

/// 22 일정 추가 · 수정 (피그마 화면 22)
///
/// - 팀 일정 / 개인 일정
/// - 제목, 시작·종료 (날짜 + 시각), 반복(안 함 / 매주)
/// - 개인 일정: 하루 종일, 내용 공개 (끄면 팀원에게 "내용 비공개")
/// - 팀 일정: 그 시간에 팀원 일정이 있으면 빨간 안내 + "다른 시간 찾기"(→ 23)
class EventFormScreen extends StatefulWidget {
  const EventFormScreen({super.key, this.eventId, this.date});

  /// 수정할 일정 id (새 일정이면 null)
  final String? eventId;

  /// 새 일정의 날짜 (20에서 고른 날짜, 없으면 오늘)
  final DateTime? date;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _memo = TextEditingController();

  Event? _original;

  /// 0 = 팀 일정, 1 = 개인 일정
  int _type = 0;
  late DateTime _start;
  late DateTime _end;
  bool _allDay = false;
  EventRepeat _repeat = EventRepeat.none;
  bool _isPublic = false;
  bool _saving = false;
  String? _titleError;

  bool get _isTeam => _type == 0;

  @override
  void initState() {
    super.initState();
    final id = widget.eventId;
    final event = id == null ? null : TeamStore.eventById(id);
    if (event != null) {
      _original = event;
      _type = event.isTeamEvent ? 0 : 1;
      _title.text = event.title;
      _location.text = event.location ?? '';
      _memo.text = event.memo ?? '';
      _start = event.startAt;
      _end = event.endAt;
      _allDay = event.allDay;
      _repeat = event.repeat;
      _isPublic = event.isPublic;
    } else {
      // 새 일정: 고른 날짜 18:00 ~ 19:00
      final day = dateOnly(widget.date ?? TeamStore.today);
      _start = DateTime(day.year, day.month, day.day, 18);
      _end = _start.add(const Duration(hours: 1));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _memo.dispose();
    super.dispose();
  }

  /// 시작 또는 종료 고르기: 날짜 → (하루 종일이 아니면) 시각
  Future<void> _pick({required bool start}) async {
    final current = start ? _start : _end;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(current.year - 1),
      lastDate: DateTime(current.year + 2),
      helpText: start ? '시작 날짜' : '종료 날짜',
      cancelText: '취소',
      confirmText: '확인',
    );
    if (date == null || !mounted) return;
    var time = TimeOfDay.fromDateTime(current);
    if (!_allDay) {
      final picked = await showTimePicker(
        context: context,
        initialTime: time,
        helpText: start ? '시작 시각' : '종료 시각',
        cancelText: '취소',
        confirmText: '확인',
      );
      if (picked == null) return;
      time = picked;
    }
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (start) {
        // 시작을 옮기면 길이를 유지한 채 종료도 같이 옮긴다
        final length = _end.difference(_start);
        _start = value;
        _end = value.add(length.isNegative ? const Duration(hours: 1) : length);
      } else {
        _end = value;
      }
    });
  }

  /// 실제로 저장될 시작·종료 (하루 종일이면 0시 ~ 23:59)
  (DateTime, DateTime) get _range => _allDay
      ? (dateOnly(_start), DateTime(_end.year, _end.month, _end.day, 23, 59))
      : (_start, _end);

  /// 일정 저장 (Firestore) — 저장이 끝난 뒤 화면을 닫는다.
  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    setState(() => _titleError = title.isEmpty ? '제목을 입력해 주세요' : null);
    if (_titleError != null) return;
    final (start, end) = _range;
    if (!end.isAfter(start)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('종료가 시작보다 늦어야 해요')));
      return;
    }
    final event = Event(
      id: _original?.id ?? TeamStore.newEventId(),
      title: title,
      type: _isTeam ? EventType.team : EventType.personal,
      ownerId: _isTeam
          ? (_original?.ownerId ?? TeamStore.myUid)
          : TeamStore.myUid,
      startAt: start,
      endAt: end,
      allDay: !_isTeam && _allDay,
      repeat: _repeat,
      isPublic: !_isTeam && _isPublic,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
      createdBy: _original?.createdBy ?? TeamStore.myUid,
    );
    setState(() => _saving = true);
    try {
      if (_original == null) {
        await TeamStore.addEvent(event); // 새 일정 저장
      } else {
        await TeamStore.updateEvent(event); // 기존 일정 수정
      }
      if (!mounted) return;
      context.pop();
    } catch (e) {
      debugPrint('일정 저장 오류: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError('일정을 저장하지 못했어요.', e))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (start, end) = _range;
    // 팀 일정일 때만: 그 시간에 개인 일정이 있는 다른 팀원
    final conflicts = _isTeam
        ? conflictOwners(
            start,
            end,
            TeamStore.events.value,
            exceptEventId: _original?.id,
            exceptOwner: TeamStore.myUid,
          )
        : const <String>[];
    final label = AppTextStyles.body14Medium;

    return Scaffold(
      appBar: AppTopBar.cancel(
        title: _original == null ? '일정 추가' : '일정 수정',
        onCancel: () => context.pop(),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  8,
                  AppSpacing.screenH,
                  16,
                ),
                children: [
                  AppSegmentedControl(
                    options: const ['팀 일정', '개인 일정'],
                    selectedIndex: _type,
                    onChanged: (i) => setState(() => _type = i),
                  ),
                  const SizedBox(height: 20),
                  AppInput(
                    label: '제목',
                    hint: _isTeam ? '예: 정기 회의' : '예: 중간고사',
                    controller: _title,
                    errorText: _titleError,
                  ),
                  const SizedBox(height: 16),
                  if (!_isTeam) ...[
                    _SwitchRow(
                      title: '하루 종일',
                      value: _allDay,
                      onChanged: (v) => setState(() => _allDay = v),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _PickBox(
                          label: '시작',
                          text: _allDay
                              ? formatMonthDayWeekday(_start)
                              : formatMonthDayWeekdayTime(_start),
                          onTap: () => _pick(start: true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PickBox(
                          label: '종료',
                          text: _allDay
                              ? formatMonthDayWeekday(_end)
                              : formatMonthDayWeekdayTime(_end),
                          onTap: () => _pick(start: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('반복', style: label),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<EventRepeat>(
                    initialValue: _repeat,
                    items: const [
                      DropdownMenuItem(
                        value: EventRepeat.none,
                        child: Text('안 함'),
                      ),
                      DropdownMenuItem(
                        value: EventRepeat.weekly,
                        child: Text('매주'),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => _repeat = v ?? EventRepeat.none),
                  ),
                  const SizedBox(height: 16),
                  AppInput(
                    label: '장소 · 링크 (선택)',
                    hint: '예: 학생회관 2층 / Zoom 링크',
                    controller: _location,
                  ),
                  const SizedBox(height: 16),
                  AppInput(
                    label: '메모 (선택)',
                    hint: '예: 각자 자료 5분씩 공유',
                    controller: _memo,
                    maxLines: 2,
                  ),
                  if (!_isTeam) ...[
                    const SizedBox(height: 16),
                    _SwitchRow(
                      title: '일정 내용 공개',
                      subtitle: "끄면 팀원에게 '내용 비공개'로 보여요",
                      value: _isPublic,
                      onChanged: (v) => setState(() => _isPublic = v),
                    ),
                  ],
                  if (conflicts.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _ConflictBox(
                      names: conflicts.map(TeamStore.memberName).toList(),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                8,
                AppSpacing.screenH,
                16,
              ),
              child: AppButton(
                label: _saving ? '저장 중...' : '저장',
                expand: true,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 라벨 + 누르면 날짜·시각을 고르는 칸
class _PickBox extends StatelessWidget {
  const _PickBox({
    required this.label,
    required this.text,
    required this.onTap,
  });

  final String label;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.body14Medium),
        const SizedBox(height: 8),
        Material(
          color: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
            side: const BorderSide(color: AppColors.borderStrong),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 52,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, style: AppTextStyles.body15),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 제목(+ 설명) + 스위치 한 줄
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.body14Medium),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: AppTextStyles.caption12.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        AppToggle(value: value, onChanged: onChanged),
      ],
    );
  }
}

/// 빨간 겹침 안내 + "다른 시간 찾기"
class _ConflictBox extends StatelessWidget {
  const _ConflictBox({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 20,
                color: AppColors.alert,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '이 시간에 ${names.join(', ')} 일정이 있어요',
                      style: AppTextStyles.body14Medium.copyWith(
                        color: AppColors.alert,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '그래도 저장하거나, AI에게 모두 되는 시간을 물어볼 수 있어요.',
                      style: AppTextStyles.caption12.copyWith(
                        color: AppColors.alert,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: '다른 시간 찾기',
              icon: Icons.auto_awesome_outlined,
              style: AppButtonStyle.outline,
              size: AppButtonSize.small,
              onPressed: () => context.go(Routes.aiAsk('meeting')),
            ),
          ),
        ],
      ),
    );
  }
}
