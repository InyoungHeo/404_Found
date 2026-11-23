import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../logic/schedule_logic.dart';
import '../logic/task_logic.dart';
import '../models/models.dart';
import '../services/event_service.dart';
import '../services/schedule_service.dart';
import '../services/task_services.dart';
import '../services/team_service.dart';
import 'sample_team_data.dart';
import 'temp_store.dart';

/// 팀 데이터 Firestore 연결
class TeamStore {
  TeamStore._();

  /// 현재 선택한 팀의 팀원 실시간 구독
  static StreamSubscription<List<TeamMember>>? _membersSub;

  /// 현재 선택한 팀의 업무 실시간 구독
  static StreamSubscription<List<Task>>? _tasksSub;

  /// 현재 선택한 팀의 일정 실시간 구독 (teams/{teamId}/events)
  static StreamSubscription<List<Event>>? _eventsSub;

  /// 로그인한 내 Firebase UID
  static String get myUid => TeamService.myUid ?? '';

  /// 오늘 날짜
  static DateTime get today => sampleToday;

  /// 지금 시각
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

  /// 팀원 목록
  static final ValueNotifier<List<TeamMember>> members = ValueNotifier(
    sampleMembers(TempStore.myRoles.value),
  );

  /// 업무 목록
  static final ValueNotifier<List<Task>> tasks = ValueNotifier(<Task>[]);

  /// 일정 목록
  static final ValueNotifier<List<Event>> events = ValueNotifier(
    sampleEvents(),
  );

  /// Firestore에서 받은 팀 일정만 따로 기억해 둔다 (teams/{teamId}/events).
  /// 화면이 보는 events = 이 팀 일정 + 팀원 모두의 07 시간표·시험기간 (syncMySchedule이 합친다)
  static List<Event> _teamEvents = sampleEvents();

  /// 업무별 과제물 버전 목록
  static final ValueNotifier<Map<String, List<Submission>>> submissions =
      ValueNotifier(sampleSubmissions());

  /// AI 제안 목록
  static final ValueNotifier<List<AiSuggestion>> suggestions = ValueNotifier(
    sampleSuggestions(),
  );

  /// 평가 기준
  static final ValueNotifier<Criteria> criteria = ValueNotifier(
    sampleCriteria(),
  );

  /// 업무별 AI 평가 결과
  static final ValueNotifier<Map<String, List<AiEvaluation>>> evaluations =
      ValueNotifier(sampleEvaluations());

  /// 업무별 피드백 댓글
  static final ValueNotifier<Map<String, List<FeedbackComment>>> comments =
      ValueNotifier(sampleComments());

  /// 내 알림 목록
  static final ValueNotifier<List<AppNotification>> notifications =
      ValueNotifier(sampleNotifications());

  /// 안 읽은 알림 수
  static int get unreadCount =>
      notifications.value.where((n) => !n.read).length;

  /// 여러 값 중 하나라도 바뀌면 화면 다시 그리기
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

  /// 로그아웃할 때 팀 안 데이터 초기화
  static void reset() {
    team.value = sampleTeamInfo();

    _membersSub?.cancel();
    _membersSub = null;

    _tasksSub?.cancel();
    _tasksSub = null;

    _eventsSub?.cancel();
    _eventsSub = null;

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

  /// 팀 목록에서 선택한 팀 열기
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
        if (team.value.id != selected.id) {
          return;
        }

        members.value = <TeamMember>[];
      },
    );

    // 이전 업무 구독 종료
    _tasksSub?.cancel();
    tasks.value = <Task>[];

    // 새 팀 업무 목록 실시간 조회
    _tasksSub = TaskService.watchTasks(selected.id).listen(
      (teamTasks) {
        if (team.value.id != selected.id) {
          return;
        }

        tasks.value = teamTasks;
      },
      onError: (error) {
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

  /// 내 일정을 팀 일정 목록에 반영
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

  /// id로 업무 찾기
  static Task? taskById(String id) {
    for (final t in tasks.value) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// uid로 팀원 찾기
  static TeamMember? memberById(String uid) {
    for (final m in members.value) {
      if (m.uid == uid) return m;
    }
    return null;
  }

  /// uid → 이름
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

  /// 팀원 색 순서
  static int memberIndex(String uid) {
    final i = members.value.indexWhere((m) => m.uid == uid);
    return i < 0 ? 0 : i;
  }

  /// 최신 과제물
  static Submission? latestSubmission(String taskId) {
    final list = submissions.value[taskId];
    if (list == null || list.isEmpty) return null;
    return list.reduce((a, b) => a.version >= b.version ? a : b);
  }

  /// 과제물 버전 목록
  static List<Submission> submissionsOf(String taskId) =>
      [...?submissions.value[taskId]]
        ..sort((a, b) => a.version.compareTo(b.version));

  /// 업무 평가 목록
  static List<AiEvaluation> evaluationsOf(String taskId) =>
      [...?evaluations.value[taskId]]..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );

  /// 특정 버전 평가
  static AiEvaluation? evaluationFor(String taskId, int version) {
    final list = evaluationsOf(taskId)
        .where((e) => e.submissionVersion == version);
    return list.isEmpty ? null : list.last;
  }

  /// 최신 평가
  static AiEvaluation? latestEvaluation(String taskId) {
    final list = evaluationsOf(taskId);
    return list.isEmpty ? null : list.last;
  }

  /// 피드백 댓글
  static List<FeedbackComment> commentsOf(String taskId) =>
      [...?comments.value[taskId]]..sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );

  /// 처리되지 않은 AI 제안
  static AiSuggestion? get pendingSuggestion {
    for (final s in suggestions.value) {
      if (s.status == SuggestionStatus.pending) return s;
    }
    return null;
  }

  /// 팀장 여부
  static bool get iAmLeader => team.value.isLeader(myUid);

  // ───────────── 업무 ─────────────

  /// 새 업무 id
  static String newTaskId() => 'task-${DateTime.now().microsecondsSinceEpoch}';

  /// 업무 추가
  static Future<void> addTask(Task task) async {
    await TaskService.createTask(teamId: team.value.id, task: task);
  }

  /// 업무 수정
  static Future<void> updateTask(Task task) async {
    await TaskService.updateTask(teamId: team.value.id, task: task);
  }

  /// 업무 삭제
  static Future<void> deleteTask(String taskId) async {
    await TaskService.deleteTask(teamId: team.value.id, taskId: taskId);
  }

  /// 완료 ↔ 할 일 변경
  static Future<void> toggleDone(String taskId) async {
    final task = taskById(taskId);
    if (task == null) return;

    final updated = task.isDone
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
          )
        // 완료 시각은 실제 지금 시각으로 저장한다.
        // (예시 날짜 today=10/21을 쓰면 완료 날짜가 항상 10/21이 되어 마감 준수율이 틀려진다)
        : task.copyWith(status: TaskStatus.done, completedAt: DateTime.now());

    await updateTask(updated);
  }

  // ───────────── 과제물 · 피드백 · 평가 ─────────────

  /// 올린 PDF 파일 내용 (과제물 id → 파일). 14 AI 평가 중에서 Gemini에 보낸다.
  /// ⚠️ 앱을 끄면 사라진다.
  /// TODO(Firebase 연결 후): Firebase Storage에 올리고 storagePath로 내려받는다.
  static final Map<String, Uint8List> _submissionFiles = {};

  /// 그 과제물의 PDF 파일 내용 (예시로 들어 있는 과제물이면 null)
  static Uint8List? submissionFile(String submissionId) => _submissionFiles[submissionId];

  /// 업무별로 마지막에 고른 과제 유형 ("AI 평가 받기"를 누를 때 고른다)
  /// TODO(Firebase 연결 후): 업무(Task)에 저장한다.
  static final Map<String, String> taskTypes = {};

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

  static void addComment(
    String taskId, {
    required String text,
    required bool isChangeRequest,
    int? submissionVersion,
    String? parentId,
  }) {
    final comment = FeedbackComment(
      id: 'cm-${DateTime.now().microsecondsSinceEpoch}',
      authorId: myUid,
      text: text,
      submissionVersion: submissionVersion,
      isChangeRequest: parentId == null && isChangeRequest,
      parentId: parentId,
      createdAt: now,
    );

    comments.value = {
      ...comments.value,
      taskId: [...?comments.value[taskId], comment],
    };
  }

  static void toggleResolved(String taskId, String commentId) {
    comments.value = {
      ...comments.value,
      taskId: [
        for (final c in comments.value[taskId] ?? const <FeedbackComment>[])
          c.id == commentId
              ? FeedbackComment(
                  id: c.id,
                  authorId: c.authorId,
                  text: c.text,
                  submissionVersion: c.submissionVersion,
                  isChangeRequest: c.isChangeRequest,
                  resolved: !c.resolved,
                  parentId: c.parentId,
                  createdAt: c.createdAt,
                )
              : c,
      ],
    };
  }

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

  // ───────────── 일정 · AI 제안 ─────────────

  static String newEventId() =>
      'event-${DateTime.now().microsecondsSinceEpoch}';

  static Event? eventById(String id) {
    for (final e in events.value) {
      if (e.id == id) return e;
    }
    return null;
  }

  static Future<void> addEvent(Event event) async {
    await EventService.createEvent(teamId: team.value.id, event: event);
  }

  static Future<void> updateEvent(Event event) async {
    await EventService.updateEvent(teamId: team.value.id, event: event);
  }

  static Future<void> deleteEvent(String eventId) async {
    await EventService.deleteEvent(teamId: team.value.id, eventId: eventId);
  }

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

  // ───────────── 마이페이지 · 알림 ─────────────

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

  static void markRead(String id) {
    notifications.value = [
      for (final n in notifications.value) n.id == id ? _read(n) : n,
    ];
  }

  static void markAllRead() {
    notifications.value = [for (final n in notifications.value) _read(n)];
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
