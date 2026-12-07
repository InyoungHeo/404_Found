import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/team_store.dart';
import '../../logic/evaluation_logic.dart';
import '../../logic/metrics_logic.dart';
import '../../logic/schedule_logic.dart';
import '../../logic/task_logic.dart';
import '../../models/models.dart';
import '../../router/routes.dart';
import '../../services/gemini_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_utils.dart';
import '../../widgets/widgets.dart';
import '../../utils/error_message.dart';
import '../metrics/metrics_widgets.dart' show MetricBar;

/// 23 AI 도우미 (피그마 화면 23, 하단 탭: AI)
///
/// 채팅 화면. 빠른 버튼(회의 잡기 · 역할 추천 · 진행 현황 요약) + 직접 입력.
/// 바꾸기 전엔 항상 확인을 받는다 (회의는 "①로 팀 일정 추가"를 눌러야 추가됨).
///
/// 답 만드는 방식 (Gemini Function Calling)
/// - 빠른 버튼: Gemini 없이 바로 실행 (빠르고 항상 같은 결과, 하루 한도도 안 씀)
/// - 직접 입력: Gemini가 앱 기능(회의 잡기 · 역할 추천 · 진행 현황 요약) 중 하나를 고르면
///   앱의 기존 로직이 실행한다. 기능에 없는 질문은 팀 업무 정보를 참고해 Gemini가 글로 답한다.
/// - Gemini가 실패하면(한도 초과·네트워크 등) 낱말 규칙으로 대신 답한다.
/// - 팀원 개인 일정은 Gemini에 보내지 않는다.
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
      slots = const [],
      taskTitle = '',
      recommendation = null;
  _Message.ai(
    this.text, {
    this.kind = _Kind.text,
    this.slots = const [],
    this.taskTitle = '',
    this.recommendation,
  }) : fromUser = false;

  final bool fromUser;
  final String text;
  final _Kind kind;

  /// 회의 시간 후보 (kind == meeting)
  final List<DateTime> slots;

  /// 담당자를 추천한 업무 이름 (kind == assignee)
  final String taskTitle;

  /// 담당자 추천 결과 (kind == assignee)
  final AssigneeRecommendation? recommendation;
}

/// AI 답 종류
enum _Kind { text, meeting, summary, role, assignee, loading }

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  final List<_Message> _messages = [
    _Message.ai('무엇을 도와드릴까요?\n회의 시간 찾기, 역할 추천, 진행 현황 요약을 할 수 있어요.'),
  ];

  /// 회의 후보 중 고른 번호 (말풍선 순서 → 고른 후보 번호)
  final Map<int, int> _pickedSlot = {};

  /// 이미 팀 일정으로 추가한 회의 말풍선
  final Set<int> _added = {};

  /// Gemini 답을 기다리는 중
  bool _thinking = false;

  /// "어떤 업무의 담당자를 추천할까요?"라고 물은 뒤 업무 이름을 기다리는 중
  bool _awaitingTaskTitle = false;

  /// 바꿀 대상을 알 수 없을 때 되묻는 말 ("그거 좀 바꿔줘")
  static const _askWhatToChange =
      '어떤 걸 바꿀까요?\n바꿀 업무나 일정 이름과 무엇을 바꿀지 알려 주세요.';

  /// 질문이 너무 길면 Gemini에 보내지 않고 하나씩 물어 달라고 안내한다
  static const _maxQuestionLength = 300;
  static const _askOneAtATime =
      '질문이 길어서 한 번에 정확하게 답하기 어려워요.\n궁금한 걸 하나씩 물어봐 주시면 차근차근 답해 드릴게요.';

  /// 업무 이름 없이 담당자 추천을 부탁했을 때 되묻는 말
  static const _askTaskTitle =
      '어떤 업무의 담당자를 추천할까요?\n업무 이름을 알려 주세요. (예: API 연결)';

  final _gemini = GeminiService();

  /// 이 문장들은 뜻이 분명해서 Gemini 없이 바로 실행한다 (띄어쓰기·문장부호 무시, 완전히 같을 때만)
  static const _exactActions = <String, String>{
    '다음주에다같이되는시간으로회의잡아줘': 'find_meeting_slots',
    '회의잡아줘': 'find_meeting_slots',
    '회의시간찾아줘': 'find_meeting_slots',
    '회의시간추천해줘': 'find_meeting_slots',
    '역할추천해줘': 'recommend_roles',
    '역할분배해줘': 'recommend_roles',
    '진행현황요약해줘': 'summarize_progress',
    '진행현황알려줘': 'summarize_progress',
    '담당자추천해줘': 'ask_task_title',
  };

  /// 같은 질문 + 같은 팀 정보면 Gemini를 다시 부르지 않고 저장한 답을 쓴다 (앱을 끄면 사라짐)
  static final Map<String, AssistantReply> _cache = {};

  /// 크레딧 부족처럼 다시 해도 안 되는 오류가 나면, 앱을 다시 켤 때까지 Gemini를 부르지 않는다
  static String? _aiDownReason;

  /// 띄어쓰기·문장부호를 지운 글 (같은 문장인지 비교용)
  static String _normalize(String text) =>
      text.replaceAll(RegExp(r'[\s?!.,~·]'), '');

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
    _focus.dispose();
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

  /// 빠른 버튼: Gemini 없이 바로 답한다
  void _sendQuick(String prompt) {
    if (_thinking) return;
    _awaitingTaskTitle = false; // 다른 버튼을 누르면 업무 이름 기다리기는 끝
    setState(() {
      _messages.add(_Message.user(prompt));
      _messages.add(_answer(prompt));
    });
    _scrollToEnd();
  }

  /// 직접 입력: 내 말을 올리고 Gemini에게 묻는다
  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _thinking) return;
    // Gemini에 보낼 최근 대화 (방금 쓴 말 제외)
    // 카드 답도 무엇을 보여줬는지 한 줄로 넣어서 "그럼 그 업무는?" 같은 이어지는 질문을 알아듣게 한다
    final history = [
      for (final m in _messages)
        if (m.kind != _Kind.loading)
          (fromUser: m.fromUser, text: _historyText(m)),
    ];
    final recent = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    setState(() {
      _thinking = true;
      _messages.add(_Message.user(trimmed));
      _messages.add(_Message.ai('', kind: _Kind.loading));
    });
    final index = _messages.length - 1; // 답이 들어갈 자리
    _input.clear();
    _scrollToEnd(); // 맨 아래로

    _Message reply;
    try {
      reply = await _reply(trimmed, recent);
    } catch (e) {
      // 어떤 오류가 나도 "생각하는 중"에 멈춰 있지 않게 한다
      debugPrint('AI 도우미 답 만들기 오류: $e');
      reply = _Message.ai('답을 만들지 못했어요. 다시 보내 주세요.');
    }
    if (!mounted) return;
    setState(() {
      _messages[index] = reply;
      _thinking = false;
    });
    _focus.requestFocus(); // 바로 다음 질문을 쓸 수 있게
    _scrollToEnd();
  }

  /// 대화 기록용 글 (카드는 무엇을 보여줬는지 한 줄로)
  String _historyText(_Message m) => switch (m.kind) {
    _Kind.meeting => '${m.text} (회의 후보: ${m.slots.map(formatMonthDayWeekdayTime).join(', ')})',
    _Kind.role => '[역할 추천 카드: 선호 역할이 더 맞는 업무와 팀원별 남은 업무량을 보여줌]',
    _Kind.summary => '[진행 현황 카드: 진행률, 남은 업무, 마감 준수율, AI 평가 점수, 미해결 피드백, 이번 주 마감, 마감 지난 업무를 보여줌]',
    _Kind.assignee =>
      '[담당자 추천 카드: 업무 "${m.taskTitle}"는 '
          '${TeamStore.memberName(m.recommendation?.uid ?? '')}님 추천]',
    // 긴 질문은 Gemini에 보내지 않았으니 기록에도 통째로 넣지 않는다 (크레딧·엉뚱한 답 방지)
    _ when m.fromUser && m.text.length > _maxQuestionLength =>
      '(긴 질문, 하나씩 물어 달라고 안내함)',
    _ => m.text,
  };

  /// 직접 입력에 대한 답 만들기
  /// 1) 뜻이 분명한 정해진 문장 → 바로 실행  2) 같은 질문을 했으면 저장한 답
  /// 3) Gemini에게 묻기  4) 실패하면 낱말 규칙
  Future<_Message> _reply(
    String text,
    List<({bool fromUser, String text})> recent,
  ) async {
    // 긴 질문은 여러 부탁이 섞여서 하나만 답하게 되므로, 하나씩 물어 달라고 안내한다
    if (text.length > _maxQuestionLength) {
      _awaitingTaskTitle = false; // 업무 이름을 기다리던 중이었어도 끝낸다
      return _Message.ai(_askOneAtATime);
    }

    final key = _normalize(text);
    final exact = _exactActions[key];

    // 바로 전에 "어떤 업무의 담당자를 추천할까요?"라고 물었으면, 이번 말을 업무 이름으로 본다
    // (다른 기능을 부탁하는 말이나 질문이면 평소처럼 처리한다)
    if (_awaitingTaskTitle) {
      _awaitingTaskTitle = false;
      final title = _quotedTitle(text) ?? text.trim();
      final isOtherRequest = exact != null ||
          title.length > 30 ||
          _has(text, ['?', '회의', '요약', '현황', '진행', '역할', '알려']);
      if (!isOtherRequest) return _assigneeMessage(title, '');
    }

    if (exact != null) return _runAction(exact);

    if (_aiDownReason != null) {
      return _answer(text, aiFailedReason: _aiDownReason);
    }

    final context = _teamContext();
    final cacheKey = '$key|${context.hashCode}';
    final cached = _cache[cacheKey];
    if (cached != null) return _fromReply(cached);

    try {
      final r = await _gemini.assist(
        message: text,
        teamContext: context,
        history: recent,
      );
      _cache[cacheKey] = r;
      // await를 붙여야 _fromReply 안에서 난 오류도 아래 catch가 잡는다
      return await _fromReply(r);
    } catch (e) {
      debugPrint('AI 도우미 오류, 낱말 규칙으로 대신 답함: $e');
      final reason = e is GeminiEvaluationException ? e.message : '$e';
      if (reason.contains('크레딧') || reason.contains('앱 인증')) {
        _aiDownReason = reason; // 다시 해도 안 되는 오류
      }
      return _answer(text, aiFailedReason: reason);
    }
  }

  Future<_Message> _fromReply(AssistantReply r) async {
    if (r.action == 'recommend_assignee') {
      final title = '${r.args['title'] ?? ''}'.trim();
      // 업무 이름이 없으면 어떤 업무인지 되묻는다
      if (title.isEmpty) return _askTitleMessage();
      return _assigneeMessage(title, '${r.args['description'] ?? ''}'.trim());
    }
    final text = r.text ?? '';
    // Gemini가 글로 업무 이름을 되물었으면 다음 말을 업무 이름으로 받는다
    if (r.action == null && text.contains('어떤 업무의 담당자')) _awaitingTaskTitle = true;
    return r.action != null ? _runAction(r.action!) : _Message.ai(text);
  }

  /// 어떤 업무의 담당자를 추천할지 되묻기
  _Message _askTitleMessage() {
    _awaitingTaskTitle = true;
    return _Message.ai(_askTaskTitle);
  }

  /// 업무 하나의 담당자 추천 (10 업무 화면 "AI 추천 받기"와 같은 방식)
  /// Gemini가 필요한 역할과 난이도를 보고 → 계산식(recommendAssignee)이 담당자를 고른다.
  Future<_Message> _assigneeMessage(String title, String description) async {
    final members = TeamStore.members.value;
    final roleOptions = {for (final m in members) ...m.preferredRoles}.toList();
    try {
      final a = await _gemini.analyzeTask(
        title: title,
        description: description,
        roleOptions: roleOptions,
        referenceTasks: [
          for (final t in _tasksExcept(title))
            if (t.difficulty != null) (title: t.title, difficulty: t.difficulty!),
        ],
      );
      return _assigneeResult(
        title,
        description,
        roles: a.roles,
        difficulty: a.difficulty,
        note: 'AI가 본 난이도: ${_levels[a.difficulty] ?? '보통'}',
      );
    } catch (e) {
      debugPrint('업무 분석 오류, 단어로 역할을 찾음: $e');
      return _assigneeResult(
        title,
        description,
        note: 'AI가 판단하지 못해서 업무 이름의 단어로 역할을 찾고, 난이도는 보통으로 계산했어요.',
      );
    }
  }

  static const _levels = {1: '쉬움', 2: '보통', 3: '어려움'};

  /// 같은 이름의 업무가 이미 있으면 그 업무는 빼고 센다 (자기 자신 때문에 업무량이 늘지 않게)
  List<Task> _tasksExcept(String title) {
    final key = _normalize(title);
    return TeamStore.tasks.value.where((t) => _normalize(t.title) != key).toList();
  }

  /// 계산식으로 담당자를 고른다 (Gemini 없이)
  _Message _assigneeResult(
    String title,
    String description, {
    List<String>? roles,
    int difficulty = 2,
    required String note,
  }) {
    final r = recommendAssignee(
      title: title,
      description: description,
      dueAt: null, // 마감일은 아직 몰라서 개인 일정 경고는 업무 화면에서 확인한다
      members: TeamStore.members.value,
      tasks: _tasksExcept(title),
      events: TeamStore.events.value,
      requiredRoles: roles,
      difficulty: difficulty,
    );
    if (r == null) return _Message.ai('팀원이 없어서 담당자를 추천할 수 없어요.');
    return _Message.ai(note, kind: _Kind.assignee, taskTitle: title, recommendation: r);
  }

  /// "새 업무 'API 연결' 누구한테 맡겨?"처럼 따옴표 안에 쓴 업무 이름
  static String? _quotedTitle(String text) {
    final m = RegExp('[\'"‘’“”]([^\'"‘’“”]{1,40})[\'"‘’“”]').firstMatch(text);
    final t = m?.group(1)?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// Gemini가 고른 기능을 앱이 실행한다
  _Message _runAction(String action) => switch (action) {
    'find_meeting_slots' => _meetingMessage(),
    'recommend_roles' => _Message.ai('', kind: _Kind.role),
    'summarize_progress' => _Message.ai('', kind: _Kind.summary),
    'ask_task_title' => _askTitleMessage(),
    _ => _Message.ai('아직 이 요청은 도와드리기 어려워요. 아래 버튼으로 물어봐 주세요.'),
  };

  /// 회의 시간 후보 찾기 (다음 주, 팀원 모두 빈 시간)
  _Message _meetingMessage() {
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

  /// Gemini에 보낼 팀 정보
  /// 사용자가 물을 만한 것(내 업무, 마감, 팀원 업무, AI 점수, 피드백, 팀 일정)에 답할 수 있게 담는다.
  /// 팀원 개인 일정·시간표는 보내지 않는다 (팀 일정만).
  String _teamContext() {
    final today = dateOnly(TeamStore.today);
    final team = TeamStore.team.value;
    final tasks = TeamStore.tasks.value;
    final members = TeamStore.members.value;
    final me = TeamStore.myUid;
    String day(DateTime d) => formatMonthDayWeekday(d);
    String cut(String t, int n) {
      final one = t.replaceAll(RegExp(r'\s+'), ' ').trim();
      return one.length > n ? '${one.substring(0, n)}…' : one;
    }

    // 숫자는 화면(08, 16~19)과 같은 함수로 앱이 계산해서 넣는다 (Gemini가 직접 세면 틀릴 수 있다)
    final now = TeamStore.now;
    final evaluations = TeamStore.evaluations.value;
    final progress = teamProgress(tasks);
    final teamRate = deadlineRate(tasks, now);
    final teamAi = averageScore(taskScores(tasks, evaluations));
    final teamOverdue = tasks.where((t) => t.isOverdue(now)).length;
    final metrics = {
      for (final x in allMemberMetrics(members, tasks, evaluations, now)) x.member.uid: x,
    };
    String rateText(DeadlineRate d) =>
        d.percent == null ? '아직 없음' : '${d.percent}% (${deadlineFormula(d)})';
    // 업무량 = 난이도 합 (쉬움 1 · 보통 2 · 어려움 3)
    int load(String uid, {required bool remainingOnly}) => tasks
        .where((t) => t.assigneeId == uid && (!remainingOnly || !t.isDone))
        .fold<int>(0, (s, t) => s + t.difficultyOrDefault);

    final lines = <String>[
      '오늘: ${day(today)}',
      '팀: ${team.name}'
          '${team.course == null || team.course!.isEmpty ? '' : ' (과목: ${team.course})'}'
          '${team.finalDueAt == null ? '' : ' / 최종 마감 ${day(team.finalDueAt!)}'}',
      '나: ${TeamStore.memberName(me)}',
      '',
      '팀 지표 (앱이 계산한 값):',
      '· 진행률 ${progress.percent}% (완료 ${progress.done} / 전체 ${progress.total})'
          ' / 남은 업무 ${progress.total - progress.done}개 / 마감 지난 업무 $teamOverdue개',
      '· 마감 준수율 ${rateText(teamRate)}'
          ' / AI 평가 평균 ${teamAi == null ? '없음' : '$teamAi점'}'
          ' / 종합 점수 ${overallText(overallScore(teamRate.percent, teamAi))}',
      '',
      '팀원 (남은 업무량 = 남은 업무 난이도 합, 맡은 업무량 = 완료 포함 난이도 합, 쉬움 1 · 보통 2 · 어려움 3):',
      for (final m in members)
        '· ${m.name}${m.uid == me ? '(나)' : ''}'
            '${m.uid == team.ownerId ? ' [팀장]' : ''}'
            ' / 선호 역할: ${m.preferredRoles.isEmpty ? '없음' : m.preferredRoles.join(', ')}'
            ' / 완료 ${memberWorkload(tasks, m.uid).done} / 전체 ${memberWorkload(tasks, m.uid).total}'
            ' / 남은 업무 ${remainingCount(tasks, m.uid)}개'
            ' / 남은 업무량 ${load(m.uid, remainingOnly: true)}'
            ' / 맡은 업무량 ${load(m.uid, remainingOnly: false)}'
            ' / 마감 준수율 ${metrics[m.uid] == null ? '아직 없음' : rateText(metrics[m.uid]!.deadline)}'
            ' / AI 평가 ${metrics[m.uid]?.aiAverage == null ? '없음' : '${metrics[m.uid]!.aiAverage}점'}'
            ' / 종합 점수 ${overallText(metrics[m.uid]?.overall)}',
      '',
      '업무 (마감 빠른 순, 최대 40개):',
    ];

    final sorted = [...tasks]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    for (final t in sorted.take(40)) {
      // 완료: 완료일과 기한 내/지연 · 남은 업무: D-day 또는 며칠 지났는지 (17 화면과 같은 계산)
      final String state;
      if (t.isDone) {
        final c = t.completedAt;
        state = c == null
            ? '완료'
            : '완료 ${day(c)} (${t.isOnTime ? '기한 내' : '${lateDays(t)}일 지연'})';
      } else if (t.isOverdue(now)) {
        state = '마감 지남 (${overdueDays(t, now)}일 지남)';
      } else {
        final left = dateOnly(t.dueAt).difference(today).inDays;
        state = left <= 0 ? '진행 중 (오늘 마감)' : '진행 중 (D-$left)';
      }
      final subs = TeamStore.submissionsOf(t.id);
      final ev = TeamStore.latestEvaluation(t.id);
      final open = unresolvedCount(TeamStore.commentsOf(t.id));
      final parts = <String>[
        t.title,
        '담당 ${TeamStore.memberName(t.assigneeId)}${t.assigneeId == me ? '(나)' : ''}',
        '마감 ${day(t.dueAt)}',
        state,
        if (t.assignmentType.isNotEmpty) '과제 유형 ${t.assignmentType}',
        if (t.difficulty != null) '난이도 ${const {1: '쉬움', 2: '보통', 3: '어려움'}[t.difficulty]}',
        if (t.requiredRoles.isNotEmpty) '필요 역할 ${t.requiredRoles.join(', ')}',
        subs.isEmpty ? '과제물 없음' : '과제물 v${subs.last.version}',
        if (ev != null) 'AI 평가 ${ev.totalScore}점',
        // 내 업무만 AI 평가 요약 한 줄 ("내 보고서 뭐 고쳐야 돼?"용, 길어지지 않게)
        if (ev != null && t.assigneeId == me && ev.summaryLines.isNotEmpty)
          'AI 평가 요약: ${cut(ev.summaryLines.first, 60)}',
        if (open > 0) '미해결 피드백 $open건',
        if (t.description.trim().isNotEmpty) '설명: ${cut(t.description, 60)}',
      ];
      lines.add('· ${parts.join(' / ')}');
    }
    if (tasks.isEmpty) lines.add('· 아직 업무가 없어요');

    // 팀 일정만 (개인 일정 제외), 오늘부터 2주
    final until = today.add(const Duration(days: 14));
    final teamEvents = TeamStore.events.value
        .where(
          (e) =>
              e.type == EventType.team &&
              !e.startAt.isBefore(today) &&
              e.startAt.isBefore(until),
        )
        .toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    lines
      ..add('')
      ..add('팀 일정 (오늘부터 2주):');
    for (final e in teamEvents.take(15)) {
      lines.add(
        '· ${e.title} / ${e.allDay ? day(e.startAt) : formatMonthDayWeekdayTime(e.startAt)}'
        '${e.location == null || e.location!.isEmpty ? '' : ' / 장소 ${e.location}'}',
      );
    }
    if (teamEvents.isEmpty) lines.add('· 잡힌 팀 일정이 없어요');

    return lines.join('\n');
  }

  /// 요청 글을 보고 답 만들기 (빠른 버튼 · Gemini 실패 시 쓰는 낱말 규칙)
  _Message _answer(String text, {String? aiFailedReason}) {
    // "회의 취소해줘"처럼 바꾸거나 없애는 요청은 낱말만 보고 카드를 띄우면 틀린 답이 된다
    final isChange = _has(text, [
      // "완료된 거 빼고 알려줘"처럼 조회 질문에도 들어가는 '빼', '말고'는 넣지 않는다
      '취소', '삭제', '지워', '바꿔', '변경', '수정', '옮겨', '미뤄',
    ]);
    // "그거 좀 바꿔줘"처럼 무엇을 바꿀지 모르면 먼저 되묻는다
    if (isChange && _has(text, ['그거', '이거', '저거', '그것', '이것', '저것'])) {
      return _Message.ai(_askWhatToChange);
    }
    if (isChange) {
      return _Message.ai(
        aiFailedReason != null
            ? 'AI에게 묻지 못했어요.\n이유: $aiFailedReason\n일정·업무를 바꾸거나 지우는 건 일정 탭이나 업무 화면에서 직접 할 수 있어요.'
            : '일정·업무를 바꾸거나 지우는 건 일정 탭이나 업무 화면에서 직접 할 수 있어요.',
      );
    }
    final quoted = _quotedTitle(text);
    if (quoted != null && _has(text, ['맡', '담당', '누구', '누가'])) {
      return _assigneeResult(
        quoted,
        '',
        note: aiFailedReason != null
            ? 'AI에게 묻지 못해서 업무 이름의 단어로 역할을 찾고, 난이도는 보통으로 계산했어요.'
            : '난이도는 보통으로 계산했어요.',
      );
    }
    // "담당자 누구야?" 같은 조회 질문은 되묻지 않게 '누구', '누가'는 넣지 않는다
    if (quoted == null && _has(text, ['담당자']) && _has(text, ['추천', '정해'])) {
      return _askTitleMessage();
    }
    if (_has(text, ['회의', '시간', '미팅', '일정'])) {
      return _meetingMessage();
    }
    if (_has(text, ['역할', '추천', '분배', '몰', '맡', '담당'])) {
      return _Message.ai('', kind: _Kind.role);
    }
    if (_has(text, ['요약', '현황', '진행', '지표'])) {
      return _Message.ai('', kind: _Kind.summary);
    }
    return _Message.ai(
      aiFailedReason != null
          ? 'AI에게 묻지 못했어요.\n이유: $aiFailedReason\n아래 버튼은 AI 없이도 쓸 수 있어요.'
          : '아직 이 요청은 이해하지 못했어요. 아래 버튼으로 물어봐 주세요.',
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
        SnackBar(content: Text(friendlyError('회의를 추가하지 못했어요.', e))),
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
                      onTap: () => _sendQuick(prompt),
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
                      focusNode: _focus,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: const InputDecoration(hintText: 'AI에게 요청하기'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: _thinking ? AppColors.border : AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _thinking ? null : () => _send(_input.text),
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
      _Kind.assignee => _AssigneeAnswer(
        title: m.taskTitle,
        recommendation: m.recommendation!,
        note: m.text,
      ),
      _Kind.loading => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            '생각하는 중이에요…',
            style: AppTextStyles.body14.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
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

/// 진행 현황 요약 답: 진행률(막대) · 남은 업무 / 마감 준수율 / AI 평가 점수 / 남은 것
/// / 마감 지난 업무(최대 3개) + "지표 자세히 보기"
class _SummaryAnswer extends StatelessWidget {
  const _SummaryAnswer();

  /// 마감 지난 업무는 이만큼만 이름을 보여 주고 나머지는 "외 n건"
  static const _overdueShown = 3;

  @override
  Widget build(BuildContext context) {
    final tasks = TeamStore.tasks.value;
    final now = TeamStore.now;
    // 진행률: 08 팀 홈과 같은 계산 (완료 ÷ 전체)
    final progress = teamProgress(tasks);
    final remaining = progress.total - progress.done;
    // 마감이 지났는데 안 끝낸 업무 (마감이 오래된 순)
    final overdue = tasks.where((t) => t.isOverdue(now)).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final secondary = AppTextStyles.caption12.copyWith(color: AppColors.textSecondary);
    final rate = deadlineRate(tasks, now);
    final deadline = rate.percent;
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
        // 진행률 + 막대 + 남은 업무
        row('진행률', '${progress.percent}%'),
        const SizedBox(height: 4),
        MetricBar(value: progress.ratio, height: 6),
        const SizedBox(height: 4),
        Text(
          '완료 ${progress.done} / 전체 ${progress.total} · 남은 업무 $remaining개',
          style: secondary,
        ),
        const SizedBox(height: 6),
        row('마감 준수율', deadline == null ? '–' : '$deadline%'),
        row('AI 평가 점수', ai == null ? '–' : '$ai점'),
        const SizedBox(height: 6),
        Text(
          '미해결 피드백 $unresolved건과 이번 주 마감 $dueThisWeek건이 남았어요.',
          style: AppTextStyles.body14,
        ),
        // 마감 지난 업무 (없으면 안 보임)
        if (overdue.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.alertBg,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.alert),
                    const SizedBox(width: 4),
                    Text(
                      '마감 지난 업무 ${overdue.length}건',
                      style: AppTextStyles.caption13Medium.copyWith(color: AppColors.alert),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                for (final t in overdue.take(_overdueShown))
                  Text(
                    '· ${t.title} (${TeamStore.memberName(t.assigneeId)}) · ${overdueDays(t, now)}일 지남',
                    style: AppTextStyles.caption13Medium.copyWith(fontWeight: FontWeight.w400),
                  ),
                if (overdue.length > _overdueShown)
                  Text('외 ${overdue.length - _overdueShown}건', style: secondary),
              ],
            ),
          ),
        ],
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

/// 담당자 추천 답 ("새 업무 'API 연결' 누구한테 맡기면 좋을까?")
/// 10 업무 화면 "AI 추천 받기"와 같은 계산. 실제로 맡기는 건 새 업무 화면에서 사람이 한다.
class _AssigneeAnswer extends StatelessWidget {
  const _AssigneeAnswer({
    required this.title,
    required this.recommendation,
    required this.note,
  });

  final String title;
  final AssigneeRecommendation recommendation;

  /// AI가 본 난이도 등 한 줄
  final String note;

  @override
  Widget build(BuildContext context) {
    final r = recommendation;
    final secondary = AppTextStyles.caption12.copyWith(color: AppColors.textSecondary);
    final top = r.candidates.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('"$title" 담당자 추천', style: AppTextStyles.body14Medium),
        const SizedBox(height: 4),
        Text(
          assigneeHeadline(TeamStore.memberName(r.uid), r),
          style: AppTextStyles.body14,
        ),
        const SizedBox(height: 4),
        if (r.neededRoles.isNotEmpty)
          Text('필요한 역할: ${r.neededRoles.join(', ')}', style: secondary),
        if (note.isNotEmpty) Text(note, style: secondary),
        const SizedBox(height: 8),
        for (var i = 0; i < top.length; i++) ...[
          Text(
            '${i + 1}. ${TeamStore.memberName(top[i].uid)} · '
            '맡으면 업무량 ${top[i].loadBefore} → ${top[i].loadsAfter[top[i].uid] ?? top[i].loadBefore}',
            style: AppTextStyles.caption13Medium.copyWith(fontWeight: FontWeight.w400),
          ),
          if (top[i].warnings.isNotEmpty)
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: '⚠ ', style: TextStyle(color: AppColors.alert)),
                TextSpan(text: top[i].warnings.join(' · ')),
              ]),
              style: secondary,
            ),
          const SizedBox(height: 2),
        ],
        Text('업무량은 지금까지 맡은 업무(완료 포함)의 난이도 합이에요 (쉬움 1 · 보통 2 · 어려움 3)', style: secondary),
        const SizedBox(height: 10),
        AppButton(
          label: '이 업무 만들기',
          style: AppButtonStyle.outline,
          size: AppButtonSize.small,
          expand: true,
          onPressed: () => context.push(Routes.taskNewWith(title)),
        ),
        const SizedBox(height: 6),
        Text('새 업무 화면에서 마감일을 넣고 "AI 추천 받기"로 다시 확인할 수 있어요.', style: secondary),
      ],
    );
  }
}

/// 역할 추천 답 (빠른 버튼 "역할 추천")
/// 1) 역할: 지금 담당자보다 선호 역할이 더 잘 맞는 팀원이 있는 업무 (최대 3개, 누르면 업무 상세)
/// 2) 업무량: 팀원별 남은 업무량과 업무가 몰렸는지
/// 저장된 AI 재분배 제안(24)이 있으면 그 제안을 먼저 보여준다. 실제 변경은 업무 화면에서 사람이 한다.
class _RoleAnswer extends StatelessWidget {
  const _RoleAnswer();

  static String _level(int d) => switch (d) {
    1 => '쉬움',
    3 => '어려움',
    _ => '보통',
  };

  @override
  Widget build(BuildContext context) {
    final tasks = TeamStore.tasks.value;
    final members = TeamStore.members.value;
    final pending = TeamStore.pendingSuggestion;
    final roles = roleSuggestions(members, tasks);
    final balance = workloadBalance(members, tasks);
    final sorted = [...members]
      ..sort((a, b) => (balance.loads[b.uid] ?? 0).compareTo(balance.loads[a.uid] ?? 0));
    final secondary = AppTextStyles.caption12.copyWith(color: AppColors.textSecondary);
    final shown = roles.suggestions.take(3).toList();

    // 업무량 문장 (역할 추천이 있으면 짧게, 없으면 넘길 업무까지)
    final move = shown.isEmpty ? balance.moveTask : null;
    final String loadMessage;
    if (balance.isEven) {
      loadMessage = '업무가 고르게 나뉘어 있어요.';
    } else {
      final heavy = TeamStore.memberName(balance.heaviest!);
      loadMessage = move == null
          ? '$heavy님에게 업무가 몰려 있어요.'
          : '$heavy님에게 업무가 몰려 있어요. '
              '"${move.title}"(${_level(move.difficultyOrDefault)}) 업무를 '
              '${TeamStore.memberName(balance.moveTo!)}님에게 넘기면 업무가 가장 고르게 나뉘어요.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 저장된 AI 재분배 제안 (24)
        if (pending != null) ...[
          Text(pending.summary, style: AppTextStyles.body14Medium),
          const SizedBox(height: 10),
          AppButton(
            label: '제안 확인하기',
            size: AppButtonSize.small,
            expand: true,
            onPressed: () => context.push(Routes.aiSuggestion),
          ),
          const SizedBox(height: 12),
        ],

        // 1) 역할
        if (shown.isNotEmpty) ...[
          Text('역할이 더 잘 맞는 업무가 있어요', style: AppTextStyles.body14Medium),
          const SizedBox(height: 6),
          for (final r in shown) _RoleSuggestionRow(suggestion: r),
        ] else
          Text(
            roles.checked == 0
                ? '업무에 필요한 역할을 알 수 없어서 역할을 비교하지 못했어요. '
                    '새 업무를 만들 때 "AI 추천 받기"를 쓰면 필요한 역할이 저장돼요.'
                : '모든 업무가 담당자의 선호 역할에 맞게 나뉘어 있어요.',
            style: AppTextStyles.body14Medium,
          ),
        const SizedBox(height: 12),

        // 2) 업무량
        Text(
          '남은 업무량: ${sorted.map((m) => '${m.name} ${balance.loads[m.uid] ?? 0}').join(' · ')}',
          style: AppTextStyles.body14,
        ),
        Text('업무량 = 남은 업무의 난이도 합 (쉬움 1 · 보통 2 · 어려움 3)', style: secondary),
        const SizedBox(height: 4),
        Text(loadMessage, style: AppTextStyles.body14),
        if (move != null) ...[
          const SizedBox(height: 10),
          AppButton(
            label: '업무 보러 가기',
            style: AppButtonStyle.outline,
            size: AppButtonSize.small,
            expand: true,
            onPressed: () => context.push(Routes.taskDetail(move.id)),
          ),
        ],
        const SizedBox(height: 6),
        Text('담당자 변경은 업무 화면에서 직접 확인하고 바꿔요.', style: secondary),
      ],
    );
  }
}

/// 역할 추천 한 줄: · "업무" → 지금 A님 담당이에요. B님의 선호 역할(역할)과 더 잘 맞아요. (누르면 업무 상세)
class _RoleSuggestionRow extends StatelessWidget {
  const _RoleSuggestionRow({required this.suggestion});

  final RoleSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final r = suggestion;
    final from = TeamStore.memberName(r.task.assigneeId);
    final to = TeamStore.memberName(r.toUid);
    final style = AppTextStyles.caption13Medium.copyWith(fontWeight: FontWeight.w400);
    // 말풍선 배경 위에서도 누른 효과가 보이게 투명 Material로 감싼다
    return Material(
      color: Colors.transparent,
      child: InkWell(
      onTap: () => context.push(Routes.taskDetail(r.task.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '· "${r.task.title}" → 지금 $from님 담당이에요. '
                    '$to님의 선호 역할(${r.roles.join(', ')})과 더 잘 맞아요.',
                    style: style,
                  ),
                  if (r.makesUneven)
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: '⚠ ', style: TextStyle(color: AppColors.alert)),
                        TextSpan(text: '넘기면 $to님에게 업무가 몰려요'),
                      ]),
                      style: AppTextStyles.caption12.copyWith(color: AppColors.textSecondary),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textTertiary),
          ],
        ),
      ),
      ),
    );
  }
}
