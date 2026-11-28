import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/schedule_logic.dart';
import '../logic/task_logic.dart';
import '../models/models.dart';
import '../services/comment_service.dart';
import '../services/event_service.dart';
import '../services/notification_service.dart';
import '../services/schedule_service.dart';
import '../services/task_service.dart';
import '../services/team_service.dart';
import 'sample_team_data.dart';
import 'temp_store.dart';

/// 팀 안 데이터를 모아 두는 곳 (08 팀 홈 ~ 26 알림).
///
/// 화면은 데이터를 직접 갖지 않고 **반드시 여기서** 읽고 바꾼다.
/// 값이 바뀌면 그 값을 보고 있는 화면이 저절로 다시 그려진다 (ValueNotifier).
///
/// 데이터가 오는 곳
/// - Firestore 실시간 구독: 팀원(members), 업무(tasks), 팀 일정(events)
///   + 팀원 문서에 든 07 시간표·시험기간을 달력에 합친다 (syncMySchedule)
/// - 아직 앱 메모리(예시 데이터 스위치에 따라 빈 값): 과제물·댓글·평가 기준·AI 평가·AI 제안·알림
///   TODO(Firebase 연결 후): 위 항목도 Firestore 구독으로 바꾼다. 화면 파일은 고치지 않아도 된다.
class TeamStore {
  TeamStore._();

  /// 현재 선택한 팀의 팀원 실시간 구독
  static StreamSubscription<List<TeamMember>>? _membersSub;

  /// 현재 선택한 팀의 업무 실시간 구독
  static StreamSubscription<List<Task>>? _tasksSub;

  /// 현재 선택한 팀의 일정 실시간 구독 (teams/{teamId}/events)
  static StreamSubscription<List<Event>>? _eventsSub;

  /// 업무별 피드백 댓글 실시간 구독 {업무 id: 구독} (teams/{teamId}/tasks/{taskId}/comments)
  /// 업무 목록이 바뀔 때마다 새 업무는 구독을 시작하고, 지워진 업무는 끊는다.
  static final Map<String, StreamSubscription<List<FeedbackComment>>> _commentSubs = {};

  /// 로그인한 내 Firebase uid (로그인 안 했으면 빈 글자)
  static String get myUid => TeamService.myUid ?? '';

  /// 오늘 날짜.
  /// 예시 데이터 스위치(useSampleData)가 꺼져 있으면 실제 오늘, 켜져 있으면 2026-10-21 (sample_team_data.dart)
  static DateTime get today => sampleToday;

  /// 지금 시각 = "오늘" 날짜 + 실제 시:분 (과제물 올린 시각·댓글 시각에 쓴다)
  static DateTime get now {
    final t = DateTime.now();
    return DateTime(
      today.year,
      today.month,
      today.day,
      t.hour,
      t.minute,
      t.second,
    );
  }

  /// 지금 보고 있는 팀
  static final ValueNotifier<Team> team = ValueNotifier(sampleTeamInfo());

  /// 팀원 목록 (Firestore teams/{teamId}/members 실시간). 순서 = 달력 점·차트 색 순서
  static final ValueNotifier<List<TeamMember>> members = ValueNotifier(
    sampleMembers(TempStore.myRoles.value),
  );

  /// 업무 목록 (Firestore teams/{teamId}/tasks 실시간)
  static final ValueNotifier<List<Task>> tasks = ValueNotifier(<Task>[]);

  /// 달력에 보이는 일정 전체 = 팀 일정(Firestore) + 팀원 모두의 07 시간표·시험기간
  static final ValueNotifier<List<Event>> events = ValueNotifier(
    sampleEvents(),
  );

  /// Firestore에서 받은 팀 일정만 따로 기억해 둔다 (teams/{teamId}/events).
  /// 화면이 보는 events = 이 팀 일정 + 팀원 모두의 07 시간표·시험기간 (syncMySchedule이 합친다)
  static List<Event> _teamEvents = sampleEvents();

  /// 업무별 과제물 버전 목록 {업무 id: [v1, v2 …]} (12)
  static final ValueNotifier<Map<String, List<Submission>>> submissions =
      ValueNotifier(sampleSubmissions());

  /// AI 제안 목록 (24)
  static final ValueNotifier<List<AiSuggestion>> suggestions = ValueNotifier(
    sampleSuggestions(),
  );

  /// 지금 팀의 평가 기준 (13). 저장할 때마다 버전이 1씩 올라간다.
  static final ValueNotifier<Criteria> criteria = ValueNotifier(
    sampleCriteria(),
  );

  /// 업무별 AI 평가 결과 {업무 id: [평가 …]} (15, 18, 19)
  static final ValueNotifier<Map<String, List<AiEvaluation>>> evaluations =
      ValueNotifier(sampleEvaluations());

  /// 업무별 피드백 댓글 {업무 id: [댓글 …]} (12-2)
  /// Firestore teams/{teamId}/tasks/{taskId}/comments를 실시간으로 받아 채운다 (_syncCommentSubs).
  static final ValueNotifier<Map<String, List<FeedbackComment>>> comments =
      ValueNotifier(sampleComments());

  /// 내 알림 목록 (26).
  /// - 마감 알림: Cloud Function이 users/{uid}/notifications에 저장 → NotificationService가 실시간으로 받아 여기에 넣는다
  /// - 앱 안에서 만든 알림(id가 'n-'으로 시작): 앱 메모리에만 있다 (addNotification)
  static final ValueNotifier<List<AppNotification>> notifications =
      ValueNotifier(sampleNotifications());

  /// 안 읽은 알림 수 (팀 홈 종 위 숫자)
  static int get unreadCount =>
      notifications.value.where((n) => !n.read).length;

  /// 여러 값 중 하나라도 바뀌면 화면을 다시 그릴 때 쓴다.
  /// 사용 예: `ListenableBuilder(listenable: TeamStore.all, builder: ...)`
  static final Listenable all = Listenable.merge([
    team,
    members,
    tasks,
    events,
    submissions,
    suggestions,
    criteria,
    evaluations,
    comments,
    notifications,
  ]);

  /// 로그아웃할 때 팀 안 데이터를 처음 상태로 되돌린다.
  /// 실시간 구독을 모두 끊어서, 앞 계정의 업무·일정·팀원이 다음 계정 화면에 남지 않게 한다.
  static void reset() {
    team.value = sampleTeamInfo();

    _membersSub?.cancel();
    _membersSub = null;

    _tasksSub?.cancel();
    _tasksSub = null;

    _eventsSub?.cancel();
    _eventsSub = null;

    _cancelCommentSubs();

    members.value = <TeamMember>[];
    tasks.value = <Task>[];

    _teamEvents = sampleEvents();
    events.value = _teamEvents;
    submissions.value = sampleSubmissions();
    suggestions.value = sampleSuggestions();
    criteria.value = sampleCriteria();
    evaluations.value = sampleEvaluations();
    comments.value = sampleComments();
    notifications.value = sampleNotifications();
  }

  // ───────────── 읽기 ─────────────

  /// 팀 목록(03)에서 고른 팀을 연다.
  /// 이전 팀 구독을 끊고, 이 팀의 팀원·업무·일정을 Firestore에서 실시간으로 받기 시작한다.
  /// (구독 도중 다른 팀을 열었으면, 늦게 도착한 이전 팀 데이터는 무시한다)
  static void openTeam(Team selected) {
    team.value = selected;

    // 이전 팀원 구독 종료
    _membersSub?.cancel();
    members.value = <TeamMember>[];

    // 새 팀원 목록 실시간 조회
    _membersSub = TeamService.watchMembers(selected.id).listen(
      (teamMembers) {
        if (team.value.id != selected.id) {
          return;
        }

        members.value = teamMembers;
        // 팀원 문서에 시간표가 들어 있으니, 팀원이 바뀌면 달력도 다시 합친다.
        syncMySchedule();
      },
      onError: (error) {
        debugPrint('팀원 불러오기 오류: $error');
        if (team.value.id != selected.id) {
          return;
        }

        members.value = <TeamMember>[];
      },
    );

    // 이전 업무 구독 종료 (그 업무들의 댓글 구독도 같이)
    _tasksSub?.cancel();
    tasks.value = <Task>[];
    _cancelCommentSubs();
    comments.value = <String, List<FeedbackComment>>{};

    // 새 팀 업무 목록 실시간 조회
    _tasksSub = TaskService.watchTasks(selected.id).listen(
      (teamTasks) {
        if (team.value.id != selected.id) {
          return;
        }

        tasks.value = teamTasks;
        // 업무가 생기거나 지워지면 댓글 구독도 맞춘다
        _syncCommentSubs(selected.id, teamTasks);
      },
      onError: (error) {
        debugPrint('업무 불러오기 오류: $error');
        if (team.value.id != selected.id) {
          return;
        }

        tasks.value = <Task>[];
      },
    );

    // 이전 팀 일정 구독 종료
    _eventsSub?.cancel();
    _teamEvents = <Event>[];
    events.value = <Event>[];

    // 새 팀 일정 목록 실시간 조회 (teams/{teamId}/events)
    _eventsSub = EventService.watchEvents(selected.id).listen(
      (teamEvents) {
        if (team.value.id != selected.id) {
          return;
        }

        // Firestore에서 받은 팀 일정을 기억해 두고,
        // 팀원 모두의 07 시간표·시험기간과 다시 합친다.
        _teamEvents = teamEvents;
        syncMySchedule();
      },
      onError: (error) {
        debugPrint('일정 불러오기 오류: $error');
      },
    );

    // 팀 일정이 도착하기 전에도 내 시간표는 먼저 보이게
    syncMySchedule();
  }

  /// 업무 목록에 맞춰 업무별 댓글 구독을 시작하거나 끊는다.
  /// 12 과제물 화면, 23 AI 도우미 "미해결 피드백 수"가 이 값을 쓴다.
  static void _syncCommentSubs(String teamId, List<Task> teamTasks) {
    if (useSampleData) return; // 예시 데이터 모드에서는 예시 댓글을 그대로 쓴다
    final ids = {for (final t in teamTasks) t.id};

    // 지워진 업무: 구독 끊고 댓글도 빼기
    for (final id in _commentSubs.keys.where((id) => !ids.contains(id)).toList()) {
      _commentSubs.remove(id)?.cancel();
      comments.value = {...comments.value}..remove(id);
    }

    // 새 업무: 댓글 실시간 구독 시작
    for (final id in ids.where((id) => !_commentSubs.containsKey(id))) {
      _commentSubs[id] = CommentService.watchComments(teamId, id).listen(
        (list) {
          if (team.value.id != teamId) return; // 그새 다른 팀을 열었으면 무시
          comments.value = {...comments.value, id: list};
        },
        onError: (Object error) {
          debugPrint('댓글 불러오기 오류: $error');
        },
      );
    }
  }

  /// 댓글 구독을 모두 끊는다 (팀을 바꾸거나 로그아웃할 때)
  static void _cancelCommentSubs() {
    for (final sub in _commentSubs.values) {
      sub.cancel();
    }
    _commentSubs.clear();
  }

  /// 달력 일정(events)을 다시 합친다: 팀 일정 + 내 시간표 + 다른 팀원 시간표.
  ///
  /// 그래야 08 이번 주, 20 달력, 22 겹침 경고, 23 회의 시간 찾기, 10 담당자 추천이
  /// 팀원 모두의 수업·알바·시험기간을 보고 계산한다.
  /// - 시간표 칸 → 매주 반복 개인 일정 (1년 전 주부터 반복되게 해서 지난 달력에도 보인다)
  /// - 시험기간 · 특정 날짜 → 하루 종일 개인 일정 (마지막 날 23:59까지)
  /// 부르는 때: 팀 일정·팀원이 바뀔 때, 07 저장, 25 일정 공개 스위치
  static void syncMySchedule() {
    // 매주 반복 일정은 1년 전 주부터 반복되게 해서 지난 달력에도 보이게 한다.
    final anchor = weekOf(today.subtract(const Duration(days: 364))).first;

    // 한 사람의 07 일정(시간표 + 시험기간)을 달력 일정 목록으로 바꾼다.
    // id 뒤에 uid를 붙여서 사람마다 id가 겹치지 않게 한다.
    List<Event> scheduleOf(
      String uid,
      Map<int, String> cells,
      List<Event> periods,
      bool isPublic,
    ) => [
      for (final e in weeklyCellsToEvents(
        cells,
        ownerId: uid,
        anchorMonday: anchor,
        isPublic: isPublic,
      ))
        e.copyWith(id: '${e.id}-$uid'),
      for (final p in periods)
        Event(
          id: '${p.id}-$uid',
          title: p.title,
          type: EventType.personal,
          ownerId: uid,
          startAt: p.startAt,
          // 시험기간은 마지막 날 밤 11:59까지
          endAt: DateTime(p.endAt.year, p.endAt.month, p.endAt.day, 23, 59),
          allDay: true,
          isPublic: isPublic,
        ),
    ];

    events.value = [
      // 1. Firestore 팀 일정 (22에서 만든 팀 일정·개인 일정)
      ..._teamEvents,
      // 2. 내 시간표 — 앱에 있는 최신 값(TempStore)을 쓴다
      ...scheduleOf(
        myUid,
        TempStore.myWeeklyCells.value,
        TempStore.myPeriods.value,
        TempStore.showEventDetails.value,
      ),
      // 3. 다른 팀원 시간표 — Firestore members/{uid} 문서에서 온 값
      for (final m in members.value)
        if (m.uid != myUid)
          ...scheduleOf(m.uid, m.weeklyCells, m.periods, m.scheduleIsPublic),
    ];
  }

  /// id로 업무 찾기 (없으면 null)
  static Task? taskById(String id) {
    for (final t in tasks.value) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// uid로 팀원 찾기 (없으면 null)
  static TeamMember? memberById(String uid) {
    for (final m in members.value) {
      if (m.uid == uid) return m;
    }
    return null;
  }

  /// uid → 화면에 보일 이름 (팀원이 아니면 '알 수 없음')
  static String memberName(String uid) => memberById(uid)?.name ?? '알 수 없음';

  /// 팀 일정과 시간이 겹치는 사람 이름 목록 (08 홈 배지, 20 달력 안내).
  /// 나도 포함하고 "나"로 쓰며, 나를 맨 앞에 둔다. (두 화면이 같은 규칙을 쓰게 한 곳에서 계산)
  static List<String> overlapNames(Event teamEvent) {
    final uids = overlappingOwners(teamEvent, events.value);
    return [
      if (uids.contains(myUid)) '나',
      for (final uid in uids)
        if (uid != myUid) memberName(uid),
    ];
  }

  /// 팀원 색 순서 번호 (members 순서, 없으면 0)
  static int memberIndex(String uid) {
    final i = members.value.indexWhere((m) => m.uid == uid);
    return i < 0 ? 0 : i;
  }

  /// 업무의 최신 과제물 (없으면 null)
  static Submission? latestSubmission(String taskId) {
    final list = submissions.value[taskId];
    if (list == null || list.isEmpty) return null;
    return list.reduce((a, b) => a.version >= b.version ? a : b);
  }

  /// 업무의 과제물 버전 목록 (v1, v2 … 순서)
  static List<Submission> submissionsOf(String taskId) =>
      [...?submissions.value[taskId]]
        ..sort((a, b) => a.version.compareTo(b.version));

  /// 업무의 평가 목록 (오래된 것부터)
  static List<AiEvaluation> evaluationsOf(String taskId) =>
      [...?evaluations.value[taskId]]..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );

  /// 그 과제물 버전의 가장 최근 평가 (없으면 null)
  static AiEvaluation? evaluationFor(String taskId, int version) {
    final list = evaluationsOf(taskId)
        .where((e) => e.submissionVersion == version);
    return list.isEmpty ? null : list.last;
  }

  /// 업무의 가장 최근 평가 (없으면 null)
  static AiEvaluation? latestEvaluation(String taskId) {
    final list = evaluationsOf(taskId);
    return list.isEmpty ? null : list.last;
  }

  /// 업무의 피드백 댓글 (최신순)
  /// 방금 쓴 댓글은 서버 시각이 오기 전까지 createdAt이 비어 있어서 "지금"으로 본다
  /// (비어 있는 값을 아주 옛날로 보면 잠깐 맨 아래에 보였다가 위로 튀어 오른다).
  static List<FeedbackComment> commentsOf(String taskId) {
    final justNow = DateTime.now();
    return [...?comments.value[taskId]]..sort(
        (a, b) => (b.createdAt ?? justNow).compareTo(a.createdAt ?? justNow),
      );
  }

  /// 아직 처리 안 한 AI 제안 중 첫 번째 (없으면 null)
  static AiSuggestion? get pendingSuggestion {
    for (final s in suggestions.value) {
      if (s.status == SuggestionStatus.pending) return s;
    }
    return null;
  }

  /// 내가 이 팀의 팀장인지 (팀을 만든 사람 = 팀장)
  static bool get iAmLeader => team.value.isLeader(myUid);

  // ───────────── 업무 (09~11) — Firestore 저장 ─────────────
  // 저장하면 실시간 구독(watchTasks)이 새 목록을 받아 화면이 저절로 바뀐다.

  /// 새 업무 id (Firestore 문서 id로도 쓴다)
  static String newTaskId() => 'task-${DateTime.now().microsecondsSinceEpoch}';

  /// 업무 추가 (10 새 업무)
  static Future<void> addTask(Task task) async {
    await TaskService.createTask(teamId: team.value.id, task: task);
  }

  /// 업무 수정 (10 업무 수정, 11 담당자 변경, 24 AI 제안 승인)
  static Future<void> updateTask(Task task) async {
    await TaskService.updateTask(teamId: team.value.id, task: task);
  }

  /// 업무 삭제 (11 ··· 메뉴)
  static Future<void> deleteTask(String taskId) async {
    await TaskService.deleteTask(teamId: team.value.id, taskId: taskId);
  }

  /// 완료 ↔ 할 일 바꾸기 (09 동그라미 체크)
  /// 완료하면 완료 시각을 적고, 되돌리면 지운다. (마감 준수율 계산에 쓴다)
  static Future<void> toggleDone(String taskId) async {
    final task = taskById(taskId);
    if (task == null) return;

    final updated = task.isDone
        // 되돌릴 때: copyWith는 null을 "안 바꿈"으로 보기 때문에 완료 시각 없이 새로 만든다.
        ? Task(
            id: task.id,
            title: task.title,
            description: task.description,
            assigneeId: task.assigneeId,
            dueAt: task.dueAt,
            status: TaskStatus.todo,
            reminders: task.reminders,
            createdBy: task.createdBy,
            createdAt: task.createdAt,
            difficulty: task.difficulty,
            requiredRoles: task.requiredRoles,
          )
        // 완료 시각은 실제 지금 시각으로 저장한다.
        // (예시 날짜 today=10/21을 쓰면 완료 날짜가 항상 10/21이 되어 마감 준수율이 틀려진다)
        : task.copyWith(status: TaskStatus.done, completedAt: DateTime.now());

    await updateTask(updated);
  }

  // ───────────── 과제물 · 피드백 · 평가 (12~15) — 아직 앱 메모리 ─────────────

  /// 올린 PDF 파일 내용 (과제물 id → 파일). 14 AI 평가 중에서 Gemini에 보낸다.
  /// ⚠️ 앱을 끄면 사라진다.
  /// TODO(Firebase 연결 후): Firebase Storage에 올리고 storagePath로 내려받는다.
  static final Map<String, Uint8List> _submissionFiles = {};

  /// 그 과제물의 PDF 파일 내용 (예시로 들어 있는 과제물이면 null)
  static Uint8List? submissionFile(String submissionId) => _submissionFiles[submissionId];

  /// 과제물 올리기 (12 "과제물 올리기", 12-2 "새 버전 올리기")
  ///
  /// 과제물 화면에서 file_picker로 고른 PDF(fileName, bytes)를 받는다.
  /// 파일 없이 부르면 예전처럼 예시 PDF 정보만 만든다.
  /// TODO(Firebase 연결 후): Firebase Storage에 올리고
  ///   → 받은 저장 위치(storagePath)로 이 정보를 Firestore에 저장한다.
  static Submission addSubmission(String taskId, {String? fileName, Uint8List? bytes}) {
    final list = submissionsOf(taskId);
    final version = list.isEmpty ? 1 : list.last.version + 1;

    final submission = Submission(
      id: 'sub-${DateTime.now().microsecondsSinceEpoch}',
      version: version,
      fileName: fileName ?? (version == 1 ? '보고서.pdf' : '보고서_v$version.pdf'),
      storagePath: 'teams/${team.value.id}/tasks/$taskId/v$version.pdf',
      uploadedBy: myUid,
      sizeBytes: bytes?.length ?? 2400000,
      pageCount: bytes == null ? 9 : null, // 실제 파일은 쪽수를 아직 모른다
      uploadedAt: now,
    );
    if (bytes != null) _submissionFiles[submission.id] = bytes;
    submissions.value = {
      ...submissions.value,
      taskId: [...list, submission],
    };

    return submission;
  }

  /// 피드백 댓글 남기기 (12-1, 12-2 아래 입력칸)
  /// 답글은 수정 요청이 될 수 없다 (원래 댓글에서 해결 표시)
  static Future<void> addComment(
    String taskId, {
    required String text,
    required bool isChangeRequest,
    int? submissionVersion,
    String? parentId,
  }) async {
    // Firestore에 저장하면 실시간 구독(_syncCommentSubs)으로 화면에 바로 들어온다.
    await CommentService.addComment(
      teamId: team.value.id,
      taskId: taskId,
      text: text,
      isChangeRequest: isChangeRequest,
      submissionVersion: submissionVersion,
      parentId: parentId,
    );
  }

  /// 수정 요청을 해결됨 ↔ 미해결로 바꾸기 (12-2 "해결로 표시")
  static Future<void> toggleResolved(String taskId, String commentId) async {
    final list = comments.value[taskId] ?? const <FeedbackComment>[];
    final matches = list.where((c) => c.id == commentId);
    if (matches.isEmpty) return;
    await CommentService.setResolved(
      teamId: team.value.id,
      taskId: taskId,
      commentId: commentId,
      resolved: !matches.first.resolved,
    );
  }

  /// 평가 기준 저장 (13 "저장") — 새 버전이 된다. 이전 평가 점수는 그때 버전 그대로 남는다.
  static void saveCriteria(List<CriteriaItem> items) {
    criteria.value = Criteria(
      version: criteria.value.version + 1,
      items: items,
      updatedBy: myUid,
      updatedAt: now,
    );

    addNotification(
      NotificationType.criteria,
      '평가 기준이 v${criteria.value.version}로 바뀌었어요',
      '기준 · ${memberName(myUid)} · 방금',
      link: '/tasks/sample/criteria',
    );
  }

  /// AI 평가 결과 저장 (14 AI 평가 중 → 15 결과)
  ///
  /// ⚠️ 지금은 예시 점수를 만든다 (logic/evaluation_logic.dart의 makeSampleEvaluation).
  /// TODO(AI 평가 화면 연결 후): GeminiService().evaluate 결과를
  ///   Firestore(teams/{teamId}/tasks/{taskId}/evaluations)에 저장하고, 앱은 그 결과를 읽는다.
  static void addEvaluation(String taskId, AiEvaluation evaluation) {
    evaluations.value = {
      ...evaluations.value,
      taskId: [...?evaluations.value[taskId], evaluation],
    };

    addNotification(
      NotificationType.evaluation,
      'AI 평가가 끝났어요 · ${evaluation.totalScore}점',
      'AI · [${taskById(taskId)?.title ?? '업무'}] · 방금',
      link: '/tasks/$taskId/result?v=${evaluation.submissionVersion}',
    );
  }

  // ───────────── 일정 (20~23) — Firestore 저장 · AI 제안 (24) ─────────────
  // 일정을 저장하면 실시간 구독(watchEvents)이 새 목록을 받아 화면이 저절로 바뀐다.

  /// 새 일정 id (Firestore 문서 id로도 쓴다)
  static String newEventId() =>
      'event-${DateTime.now().microsecondsSinceEpoch}';

  /// id로 일정 찾기 (없으면 null)
  static Event? eventById(String id) {
    for (final e in events.value) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// 일정 추가 (22 저장, 23 "①로 팀 일정 추가") → Firestore에 저장
  static Future<void> addEvent(Event event) async {
    await EventService.createEvent(teamId: team.value.id, event: event);
  }

  /// 일정 수정 (22 수정 모드) → Firestore에 저장
  static Future<void> updateEvent(Event event) async {
    await EventService.updateEvent(teamId: team.value.id, event: event);
  }

  /// 일정 삭제 (21) → Firestore에서 삭제
  static Future<void> deleteEvent(String eventId) async {
    await EventService.deleteEvent(teamId: team.value.id, eventId: eventId);
  }

  /// AI 제안 승인 (24) — 제안대로 업무를 바꾸고 제안을 "승인됨"으로 표시한다.
  /// 팀장만 승인할 수 있다 (화면에서 막는다).
  static Future<void> approveSuggestion(String suggestionId) async {
    final suggestion = suggestions.value
        .where((s) => s.id == suggestionId)
        .firstOrNull;

    if (suggestion == null) return;

    final task = taskById(suggestion.taskId);

    if (task != null) {
      var updated = task;

      for (final change in suggestion.changes) {
        final value = change.value;
        if (value == null) continue;

        switch (change.field) {
          case 'assigneeId':
            updated = updated.copyWith(assigneeId: value);
          case 'dueAt':
            final due = DateTime.tryParse(value);
            if (due != null) updated = updated.copyWith(dueAt: due);
        }
      }

      await updateTask(updated);
    }

    _setSuggestionStatus(suggestion, SuggestionStatus.approved);

    final change = suggestion.changes
        .where((c) => c.field == 'assigneeId')
        .firstOrNull;

    addNotification(
      NotificationType.change,
      'AI 제안을 승인했어요',
      [
        '변경',
        if (change != null) '담당자 ${change.before} → ${change.after}',
        '방금',
      ].join(' · '),
      link: '/tasks/${suggestion.taskId}',
    );
  }

  /// AI 제안 거절 (24 취소와는 다르게, 다시 보이지 않게 할 때)
  static void rejectSuggestion(String suggestionId) {
    final suggestion = suggestions.value
        .where((s) => s.id == suggestionId)
        .firstOrNull;

    if (suggestion != null) {
      _setSuggestionStatus(suggestion, SuggestionStatus.rejected);
    }
  }

  static void _setSuggestionStatus(AiSuggestion s, SuggestionStatus status) {
    suggestions.value = [
      for (final x in suggestions.value)
        x.id == s.id
            ? AiSuggestion(
                id: x.id,
                taskId: x.taskId,
                summary: x.summary,
                changes: x.changes,
                reasons: x.reasons,
                status: status,
                decidedBy: myUid,
                createdAt: x.createdAt,
              )
            : x,
    ];
  }

  // ───────────── 마이페이지 · 알림 (25~26) ─────────────

  /// 내 기본 선호 역할 바꾸기 (25 "선호 역할 수정")
  /// 지금 팀에서 보이는 내 역할(25-1, AI 추천)도 같이 바꾼다.
  static void updateMyRoles(List<String> roles) {
    TempStore.myRoles.value = roles;
    TempStore.teamRoles[team.value.id] = roles;

    members.value = [
      for (final m in members.value)
        m.uid == myUid
            ? TeamMember(
                uid: m.uid,
                name: m.name,
                preferredRoles: roles,
                tools: m.tools,
                joinedAt: m.joinedAt,
                weeklyCells: m.weeklyCells,
                periods: m.periods,
                scheduleIsPublic: m.scheduleIsPublic,
              )
            : m,
    ];
  }

  /// 25 "일정 내용 공개" 스위치 — 내 시간표를 팀원에게 이름까지 보여 줄지
  static void setMyEventsPublic(bool isPublic) {
    TempStore.showEventDetails.value = isPublic;
    syncMySchedule(); // 내 달력에 바로 반영

    // Firestore에도 저장 (팀원 달력에 반영). 실패하면 터미널에만 남긴다.
    ScheduleService.saveMySchedule().catchError((Object e) {
      debugPrint('일정 공개 설정 저장 오류: $e');
    });
  }

  /// 알림 하나 읽음으로 (26에서 눌렀을 때)
  static void markRead(String id) {
    notifications.value = [
      for (final n in notifications.value) n.id == id ? _read(n) : n,
    ];
    NotificationService.markRead([id]); // Firestore에도 "읽음" 저장
  }

  /// 모두 읽음 (26 "모두 읽음")
  static void markAllRead() {
    final unreadIds = [
      for (final n in notifications.value)
        if (!n.read) n.id,
    ];
    notifications.value = [for (final n in notifications.value) _read(n)];
    NotificationService.markRead(unreadIds); // Firestore에도 "읽음" 저장
  }

  static AppNotification _read(AppNotification n) => AppNotification(
    id: n.id,
    type: n.type,
    title: n.title,
    body: n.body,
    link: n.link,
    read: true,
    createdAt: n.createdAt,
  );

  /// 앱 안에서 알림 하나 만들기 (승인·평가 완료·기준 변경 때)
  /// 25에서 "팀 변경·피드백 알림"을 껐으면 마감 알림 말고는 만들지 않는다.
  /// (마감 리마인드는 Cloud Function이 Firestore에 저장하고 NotificationService가 받아 온다)
  static void addNotification(
    NotificationType type,
    String title,
    String body, {
    String? link,
  }) {
    if (type != NotificationType.deadline &&
        type != NotificationType.overdue &&
        !TempStore.notifyTeamChanges.value) {
      return;
    }

    notifications.value = [
      AppNotification(
        id: 'n-${DateTime.now().microsecondsSinceEpoch}',
        type: type,
        title: title,
        body: body,
        link: link,
        createdAt: now,
      ),
      ...notifications.value,
    ];
  }
}
