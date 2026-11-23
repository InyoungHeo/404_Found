import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../logic/metrics_logic.dart';
import '../../logic/schedule_logic.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';

/// 23 AI 도우미 (피그마 화면 23, 하단 탭: AI)
///
/// 채팅 화면. 빠른 버튼(회의 잡기 · 역할 추천 · 진행 현황 요약) + 직접 입력.
/// 바꾸기 전엔 항상 확인을 받는다 (회의는 "①로 팀 일정 추가"를 눌러야 추가됨).
///
/// ⚠️ 지금은 요청 글에서 낱말을 보고 정해진 답을 만든다 (회의·시간 → 회의 잡기 등).
/// TODO(Firebase 연결 후): Cloud Function으로 Gemini에게 물어보고,
///   Gemini가 고른 기능(회의 잡기 등)을 앱이 실행하는 방식으로 바꾼다.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, this.ask});

  /// 다른 화면에서 들어오면서 바로 물어볼 것 ('meeting' = 회의 잡기)
  final String? ask;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

/// 채팅 말풍선 하나
class _Message {
  _Message.user(this.text)
    : fromUser = true,
      kind = _Kind.text,
      slots = const [];
  _Message.ai(this.text, {this.kind = _Kind.text, this.slots = const []})
    : fromUser = false;

  final bool fromUser;
  final String text;
  final _Kind kind;

  /// 회의 시간 후보 (kind == meeting)
  final List<DateTime> slots;
}

/// AI 답 종류
enum _Kind { text, meeting, summary, role }

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Message> _messages = [
    _Message.ai('무엇을 도와드릴까요?\n회의 시간 찾기, 역할 추천, 진행 현황 요약을 할 수 있어요.'),
  ];

  /// 회의 후보 중 고른 번호 (말풍선 순서 → 고른 후보 번호)
  final Map<int, int> _pickedSlot = {};

  /// 이미 팀 일정으로 추가한 회의 말풍선
  final Set<int> _added = {};

  @override
  void initState() {
    super.initState();
    _handleAsk(widget.ask);
  }

  @override
  void didUpdateWidget(AiAssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 탭이 이미 열려 있는데 20·22에서 "AI에게 시간 찾기"로 다시 들어온 경우
    if (widget.ask != null && widget.ask != oldWidget.ask) {
      _handleAsk(widget.ask);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 다른 화면에서 받은 요청을 대화에 넣는다.
  /// initState·didUpdateWidget 바로 뒤에 화면이 다시 그려지므로 setState 없이 넣는다.
  void _handleAsk(String? ask) {
    if (ask != 'meeting') return;
    const text = '다음 주에 다 같이 되는 시간으로 회의 잡아줘';
    _messages.addAll([_Message.user(text), _answer(text)]);
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// 내 말을 올리고 AI 답을 붙인다
  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _messages.add(_Message.user(trimmed));
      _messages.add(_answer(trimmed));
    });
    _input.clear();
    _scrollToEnd(); // 맨 아래로
  }

  /// 요청 글을 보고 답 만들기 (임시 규칙)
  _Message _answer(String text) {
    if (_has(text, ['회의', '시간', '미팅', '일정'])) {
      final slots = findMeetingSlots(TeamStore.events.value, TeamStore.today);
      if (slots.isEmpty) {
        return _Message.ai('다음 주에는 모두 비어 있는 시간을 찾지 못했어요. 일정 탭에서 직접 골라 주세요.');
      }
      return _Message.ai(
        '팀원 모두의 일정을 피해 후보 ${slots.length}개를 찾았어요.',
        kind: _Kind.meeting,
        slots: slots,
      );
    }
    if (_has(text, ['역할', '추천', '분배', '몰'])) {
      return _Message.ai('', kind: _Kind.role);
    }
    if (_has(text, ['요약', '현황', '진행', '지표'])) {
      return _Message.ai('', kind: _Kind.summary);
    }
    return _Message.ai(
      '아직 이 요청은 이해하지 못했어요. 아래 버튼으로 물어봐 주세요.\n(AI를 연결하면 자유롭게 대화할 수 있어요)',
    );
  }

  bool _has(String text, List<String> words) => words.any(text.contains);

  /// 고른 회의 후보를 팀 일정으로 추가하고 일정 탭으로
  Future<void> _addMeeting(int messageIndex, DateTime slot) async {
    try {
      // Firestore에 팀 일정으로 저장 (팀원 모두의 달력에 보인다)
      await TeamStore.addEvent(
        Event(
          id: TeamStore.newEventId(),
          title: '팀 회의',
          type: EventType.team,
          ownerId: TeamStore.myUid,
          startAt: slot,
          endAt: slot.add(const Duration(hours: 1)),
          memo: 'AI 도우미가 찾은 시간',
          createdBy: TeamStore.myUid,
        ),
      );
    } catch (e) {
      debugPrint('회의 일정 추가 오류: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('회의를 추가하지 못했어요. 다시 시도해 주세요.')),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _added.add(messageIndex));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${formatMonthDayWeekdayTime(slot)} 팀 회의를 추가했어요')),
    );
    context.go(Routes.scheduleOn(slot));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // 머리 줄
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                12,
                AppSpacing.screenH,
                8,
              ),
              child: Row(
                children: [
                  const AiMark(large: true),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('AI 도우미', style: AppTextStyles.title18),
                      Text(
                        '바꾸기 전엔 항상 확인을 받아요',
                        style: AppTextStyles.caption12.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // 대화
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  8,
                  AppSpacing.screenH,
                  12,
                ),
                itemCount: _messages.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _messages[i].fromUser
                      ? _UserBubble(_messages[i].text)
                      : _buildAi(i),
                ),
              ),
            ),
            // 빠른 버튼
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              child: Row(
                children: [
                  for (final (label, prompt) in const [
                    ('회의 잡기', '다음 주에 다 같이 되는 시간으로 회의 잡아줘'),
                    ('역할 추천', '역할 추천해줘'),
                    ('진행 현황 요약', '진행 현황 요약해줘'),
                  ]) ...[
                    AppChip(
                      label: label,
                      selected: false,
                      onTap: () => _send(prompt),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            // 입력칸
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                10,
                AppSpacing.screenH,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      style: AppTextStyles.body15,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: const InputDecoration(hintText: 'AI에게 요청하기'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _send(_input.text),
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: AppColors.textOnPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// AI 말풍선 (종류별 내용)
  Widget _buildAi(int index) {
    final m = _messages[index];
    final Widget body = switch (m.kind) {
      _Kind.text => Text(m.text, style: AppTextStyles.body14),
      _Kind.meeting => _MeetingAnswer(
        text: m.text,
        slots: m.slots,
        picked: _pickedSlot[index] ?? 0,
        added: _added.contains(index),
        onPick: (i) => setState(() => _pickedSlot[index] = i),
        onAdd: () => _addMeeting(index, m.slots[_pickedSlot[index] ?? 0]),
      ),
      _Kind.summary => const _SummaryAnswer(),
      _Kind.role => const _RoleAnswer(),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AiMark(),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: body,
          ),
        ),
        const SizedBox(width: 24),
      ],
    );
  }
}

/// 내 말풍선 (오른쪽, 남색)
class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        const SizedBox(width: 48),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Text(
              text,
              style: AppTextStyles.body14.copyWith(
                color: AppColors.textOnPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 회의 시간 후보 답: ① ② 고르기 + "①로 팀 일정 추가"
class _MeetingAnswer extends StatelessWidget {
  const _MeetingAnswer({
    required this.text,
    required this.slots,
    required this.picked,
    required this.added,
    required this.onPick,
    required this.onAdd,
  });

  final String text;
  final List<DateTime> slots;
  final int picked;
  final bool added;
  final ValueChanged<int> onPick;
  final VoidCallback onAdd;

  static const _numbers = ['①', '②', '③', '④'];

  @override
  Widget build(BuildContext context) {
    final count = TeamStore.members.value.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: AppTextStyles.body14),
        const SizedBox(height: 10),
        for (var i = 0; i < slots.length; i++) ...[
          Material(
            color: i == picked ? AppColors.tint : AppColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.input),
              side: BorderSide(
                color: i == picked ? AppColors.primary : AppColors.border,
                width: i == picked ? 1.5 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: added ? null : () => onPick(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Text(
                      '${_numbers[i]} ${formatMonthDayWeekdayTime(slots[i])}',
                      style: AppTextStyles.body14Medium,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '· $count명 가능',
                      style: AppTextStyles.caption12.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: added ? '팀 일정에 추가했어요' : '${_numbers[picked]}로 팀 일정 추가',
          size: AppButtonSize.small,
          expand: true,
          onPressed: added ? null : onAdd,
        ),
      ],
    );
  }
}

/// 진행 현황 요약 답: 마감 준수율 / AI 평가 점수 / 남은 것 + "지표 자세히 보기"
class _SummaryAnswer extends StatelessWidget {
  const _SummaryAnswer();

  @override
  Widget build(BuildContext context) {
    final tasks = TeamStore.tasks.value;
    final deadline = deadlineRate(tasks).percent;
    final ai = averageScore(taskScores(tasks, TeamStore.evaluations.value));
    final unresolved = TeamStore.comments.value.values.fold<int>(
      0,
      (s, list) => s + unresolvedCount(list),
    );
    // 이번 주(오늘 ~ 일요일)에 마감인 남은 업무
    final week = weekOf(TeamStore.today);
    final weekEnd = week.last.add(const Duration(days: 1));
    final dueThisWeek = tasks
        .where(
          (t) =>
              !t.isDone &&
              !t.dueAt.isBefore(dateOnly(TeamStore.today)) &&
              t.dueAt.isBefore(weekEnd),
        )
        .length;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body14.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(value, style: AppTextStyles.title18),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row('마감 준수율', deadline == null ? '–' : '$deadline%'),
        row('AI 평가 점수', ai == null ? '–' : '$ai점'),
        const SizedBox(height: 6),
        Text(
          '미해결 피드백 $unresolved건과 이번 주 마감 $dueThisWeek건이 남았어요.',
          style: AppTextStyles.body14,
        ),
        const SizedBox(height: 10),
        AppButton(
          label: '지표 자세히 보기',
          style: AppButtonStyle.outline,
          size: AppButtonSize.small,
          expand: true,
          onPressed: () => context.go(Routes.metrics),
        ),
      ],
    );
  }
}

/// 역할 추천 답: 업무가 몰린 사람 + AI 제안 확인하기 (→ 24)
class _RoleAnswer extends StatelessWidget {
  const _RoleAnswer();

  @override
  Widget build(BuildContext context) {
    final tasks = TeamStore.tasks.value;
    final members = TeamStore.members.value;
    final counts = {
      for (final m in members) m.name: remainingCount(tasks, m.uid),
    };
    final suggestion = TeamStore.pendingSuggestion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '남은 업무: ${counts.entries.map((e) => '${e.key} ${e.value}개').join(' · ')}',
          style: AppTextStyles.body14,
        ),
        const SizedBox(height: 6),
        Text(
          suggestion?.summary ??
              '업무가 고르게 나뉘어 있어요. 새 업무를 만들 때 "AI 추천 받기"를 눌러 보세요.',
          style: AppTextStyles.body14Medium,
        ),
        if (suggestion != null) ...[
          const SizedBox(height: 10),
          AppButton(
            label: '제안 확인하기',
            size: AppButtonSize.small,
            expand: true,
            onPressed: () => context.push(Routes.aiSuggestion),
          ),
        ],
      ],
    );
  }
}
