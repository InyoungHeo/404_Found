import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../logic/schedule_logic.dart';
import '../logic/task_logic.dart';
import '../models/models.dart';
import 'sample_team_data.dart';
import 'temp_store.dart';

/// ⚠️ 팀 안 데이터의 임시 저장소 (앱을 끄면 사라진다).
///
/// 08 팀 홈부터 26 알림까지, 팀 안에서 쓰는 데이터(팀원·업무·일정·과제물·AI 제안)를 모아 둔다.
/// 화면은 데이터를 직접 갖지 않고 **반드시 여기서** 읽고 바꾼다.
///
/// Firebase로 바꿀 때 (묶음 B):
/// - 아래 ValueNotifier들을 Firestore 실시간 구독(snapshots())으로 바꾼다.
/// - addTask·updateTask 같은 함수 안쪽만 Firestore 저장 코드로 바꾸면
///   화면 파일은 고치지 않아도 된다.
class TeamStore {
  TeamStore._();

  /// 로그인한 내 uid. TODO(묶음 B): FirebaseAuth.instance.currentUser!.uid
  static const String myUid = 'me';

  /// 오늘 날짜.
  /// 예시 데이터가 피그마와 같은 10/21 (수) 기준이라 일단 고정해 둔다.
  /// TODO(묶음 B): DateTime.now()로 바꾼다.
  static DateTime get today => sampleToday;

  /// 지금 시각 = "오늘" 날짜 + 실제 시:분 (올린 시각·댓글 시각에 쓴다)
  /// TODO(묶음 B): DateTime.now()로 바꾼다.
  static DateTime get now {
    final t = DateTime.now();
    return DateTime(today.year, today.month, today.day, t.hour, t.minute, t.second);
  }

  /// 지금 보고 있는 팀
  static final ValueNotifier<Team> team = ValueNotifier(sampleTeamInfo());

  /// 팀원 목록 (순서 = 달력 점·차트 색 순서)
  static final ValueNotifier<List<TeamMember>> members =
      ValueNotifier(sampleMembers(TempStore.myRoles.value));

  /// 업무 목록
  static final ValueNotifier<List<Task>> tasks = ValueNotifier(sampleTasks());

  /// 일정 목록 (팀 일정 + 팀원 개인 일정)
  static final ValueNotifier<List<Event>> events = ValueNotifier(sampleEvents());

  /// 업무별 과제물 버전 목록 {업무 id: [v1, v2 …]}
  static final ValueNotifier<Map<String, List<Submission>>> submissions =
      ValueNotifier(sampleSubmissions());

  /// AI 제안 목록
  static final ValueNotifier<List<AiSuggestion>> suggestions =
      ValueNotifier(sampleSuggestions());

  /// 지금 팀의 평가 기준 (13). 저장할 때마다 버전이 1씩 올라간다.
  static final ValueNotifier<Criteria> criteria = ValueNotifier(sampleCriteria());

  /// 업무별 AI 평가 결과 {업무 id: [평가 …]} (15, 18, 19)
  static final ValueNotifier<Map<String, List<AiEvaluation>>> evaluations =
      ValueNotifier(sampleEvaluations());

  /// 업무별 피드백 댓글 {업무 id: [댓글 …]} (12-2)
  static final ValueNotifier<Map<String, List<FeedbackComment>>> comments =
      ValueNotifier(sampleComments());

  /// 내 알림 목록 (26). TODO(Firebase 연결 후): users/{uid}/notifications 실시간 구독
  static final ValueNotifier<List<AppNotification>> notifications =
      ValueNotifier(sampleNotifications());

  /// 안 읽은 알림 수 (팀 홈 종 위 숫자)
  static int get unreadCount => notifications.value.where((n) => !n.read).length;

  /// 여러 값 중 하나라도 바뀌면 화면을 다시 그릴 때 쓴다.
  /// 사용 예: `ListenableBuilder(listenable: TeamStore.all, builder: ...)`
  static final Listenable all = Listenable.merge(
      [team, members, tasks, events, submissions, suggestions, criteria, evaluations, comments, notifications]);

  /// 로그아웃할 때 팀 안 데이터를 처음(예시 데이터) 상태로 되돌린다.
  /// 앞 계정이 만든 업무·일정·내 시간표가 다음 계정 화면에 남지 않게 한다.
  /// TODO(Firebase 연결 후): Firestore 구독으로 바뀌면 구독을 끊고 비우는 것으로 바꾼다.
  static void reset() {
    team.value = sampleTeamInfo();
    members.value = sampleMembers(const []);
    tasks.value = sampleTasks();
    events.value = sampleEvents();
    submissions.value = sampleSubmissions();
    suggestions.value = sampleSuggestions();
    criteria.value = sampleCriteria();
    evaluations.value = sampleEvaluations();
    comments.value = sampleComments();
    notifications.value = sampleNotifications();
  }

  // ───────────── 읽기 ─────────────

  /// 팀 목록(03-1)에서 고른 팀을 연다.
  /// 지금은 이름·과목·마감만 바꾸고, 업무·일정은 예시 데이터를 그대로 보여 준다.
  static void openTeam(Team selected) {
    team.value = selected;
    // 내가 이 팀에서 고른 역할(06-1)이 있으면 내 선호 역할로 쓴다.
    final roles = TempStore.teamRoles[selected.id] ?? TempStore.myRoles.value;
    members.value = sampleMembers(roles);
    syncMySchedule();
  }

  /// 온보딩·마이페이지(07)에서 입력한 내 일정을 팀 일정 목록에 넣는다.
  ///
  /// 그래야 08 이번 주, 20 달력, 22 겹침 경고, 23 회의 시간 찾기, 10 담당자 추천이
  /// 예시가 아니라 내가 입력한 수업·알바·시험기간을 보고 계산한다.
  /// - 시간표 칸 → 매주 반복 개인 일정 (1년 전 주부터 반복되게 해서 지난 달력에도 보인다)
  /// - 시험기간 · 특정 날짜 → 하루 종일 개인 일정 (마지막 날 23:59까지)
  /// - 내 일정을 하나라도 입력했으면, 예시 데이터에 있던 "나"의 개인 일정은 뺀다.
  /// - 다 지웠으면 07에서 만든 일정도 모두 뺀다.
  /// - 22 일정 추가에서 따로 만든 내 일정은 그대로 둔다.
  /// TODO(묶음 B): users/{uid}/events를 읽어 오면 이 함수는 필요 없다.
  static void syncMySchedule() {
    final hasMine = TempStore.hasMySchedule;
    final isPublic = TempStore.showEventDetails.value;
    final anchor = weekOf(today.subtract(const Duration(days: 364))).first;
    final mine = <Event>[
      ...weeklyCellsToEvents(
        TempStore.myWeeklyCells.value,
        ownerId: myUid,
        anchorMonday: anchor,
        isPublic: isPublic,
      ),
      for (final p in TempStore.myPeriods.value)
        p.copyWith(
          endAt: DateTime(p.endAt.year, p.endAt.month, p.endAt.day, 23, 59),
          isPublic: isPublic,
        ),
    ];
    events.value = [
      for (final e in events.value)
        if (!_fromMySchedule(e, includeSample: hasMine)) e,
      ...mine,
    ];
  }

  /// 07에서 만든 내 일정(my-…, period-…)인지.
  /// includeSample이 true면 예시 데이터의 내 개인 일정(e-me…)도 포함한다.
  static bool _fromMySchedule(Event e, {required bool includeSample}) =>
      e.ownerId == myUid &&
      !e.isTeamEvent &&
      (e.id.startsWith('my-') ||
          e.id.startsWith('period-') ||
          (includeSample && e.id.startsWith('e-me')));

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

  /// uid → 화면에 보일 이름 (예: 'b' → '팀원 B')
  static String memberName(String uid) => memberById(uid)?.name ?? '알 수 없음';

  /// 팀원 색 순서 번호 (나 0, 팀원 B 1, 팀원 C 2 …)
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
      [...?submissions.value[taskId]]..sort((a, b) => a.version.compareTo(b.version));

  /// 업무의 평가 목록 (오래된 것부터)
  static List<AiEvaluation> evaluationsOf(String taskId) => [...?evaluations.value[taskId]]
    ..sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));

  /// 그 과제물 버전의 가장 최근 평가 (없으면 null)
  static AiEvaluation? evaluationFor(String taskId, int version) {
    final list = evaluationsOf(taskId).where((e) => e.submissionVersion == version);
    return list.isEmpty ? null : list.last;
  }

  /// 업무의 가장 최근 평가 (없으면 null)
  static AiEvaluation? latestEvaluation(String taskId) {
    final list = evaluationsOf(taskId);
    return list.isEmpty ? null : list.last;
  }

  /// 업무의 피드백 댓글 (최신순)
  static List<FeedbackComment> commentsOf(String taskId) => [...?comments.value[taskId]]
    ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

  /// 아직 처리 안 한 AI 제안 중 첫 번째 (없으면 null)
  static AiSuggestion? get pendingSuggestion {
    for (final s in suggestions.value) {
      if (s.status == SuggestionStatus.pending) return s;
    }
    return null;
  }

  /// 내가 이 팀의 팀장인지
  static bool get iAmLeader => team.value.isLeader(myUid);

  // ───────────── 바꾸기 ─────────────
  // TODO(묶음 B): 각 함수 안쪽을 Firestore 저장 코드로 바꾼다.

  /// 새 업무 id 만들기. TODO(묶음 B): Firestore 문서 id를 쓴다.
  static String newTaskId() => 'task-${DateTime.now().microsecondsSinceEpoch}';

  /// 업무 추가 (10 새 업무)
  static void addTask(Task task) {
    tasks.value = [...tasks.value, task];
  }

  /// 업무 수정 (10 업무 수정, 11 담당자 변경)
  static void updateTask(Task task) {
    tasks.value = [
      for (final t in tasks.value) t.id == task.id ? task : t,
    ];
  }

  /// 업무 삭제 (11 ··· 메뉴)
  static void deleteTask(String taskId) {
    tasks.value = tasks.value.where((t) => t.id != taskId).toList();
  }

  /// 완료 ↔ 할 일 바꾸기 (09 동그라미 체크)
  /// 완료하면 완료 시각을 적고, 되돌리면 지운다. (마감 준수율 계산에 쓴다)
  static void toggleDone(String taskId) {
    final task = taskById(taskId);
    if (task == null) return;
    final updated = task.isDone
        // copyWith는 null을 "안 바꿈"으로 보기 때문에 되돌릴 때는 새로 만든다.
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
        // 완료 시각은 "오늘"로 적는다. TODO(묶음 B): DateTime.now() (서버 시각)
        : task.copyWith(status: TaskStatus.done, completedAt: today);
    updateTask(updated);
  }

  // ───────────── 과제물 · 피드백 · 평가 (12~15) ─────────────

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

  /// 피드백 댓글 남기기 (12-1, 12-2 아래 입력칸)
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
      // 답글은 수정 요청이 될 수 없다 (원래 댓글에서 해결 표시)
      isChangeRequest: parentId == null && isChangeRequest,
      parentId: parentId,
      createdAt: now,
    );
    comments.value = {
      ...comments.value,
      taskId: [...?comments.value[taskId], comment],
    };
    // TODO(Firebase 연결 후): 과제물 올린 사람에게 "피드백이 달렸어요" 알림
  }

  /// 수정 요청을 해결됨 ↔ 미해결로 바꾸기 (12-2 "해결로 표시")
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

  /// 평가 기준 저장 (13 "저장 (v3)") — 새 버전이 된다.
  /// 이전 평가 점수는 그때 버전 그대로 남는다.
  static void saveCriteria(List<CriteriaItem> items) {
    criteria.value = Criteria(
      version: criteria.value.version + 1,
      items: items,
      updatedBy: myUid,
      updatedAt: now,
    );
    // TODO(Firebase 연결 후): 팀원 모두에게 서버가 알림을 보낸다. 지금은 내 목록에 예시로 넣는다.
    addNotification(NotificationType.criteria, '평가 기준이 v${criteria.value.version}로 바뀌었어요',
        '기준 · ${memberName(myUid)} · 방금', link: '/tasks/sample/criteria');
  }

  /// AI 평가 결과 저장 (14 AI 평가 중 → 15 결과)
  ///
  /// ⚠️ 지금은 예시 점수를 만든다 (logic/evaluation_logic.dart의 makeSampleEvaluation).
  /// TODO(Firebase 연결 후): Cloud Function이 Gemini(V5 프롬프트)로 평가해서
  ///   Firestore에 저장하면, 앱은 그 결과를 읽기만 한다.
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

  // ───────────── 일정 · AI 제안 (20~24) ─────────────

  /// 새 일정 id. TODO(묶음 B): Firestore 문서 id를 쓴다.
  static String newEventId() => 'event-${DateTime.now().microsecondsSinceEpoch}';

  /// id로 일정 찾기 (없으면 null)
  static Event? eventById(String id) {
    for (final e in events.value) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// 일정 추가 (22, 23 "①로 팀 일정 추가")
  static void addEvent(Event event) {
    events.value = [...events.value, event];
    // TODO(Firebase 연결 후): 팀 일정이면 팀원 모두에게 알림
  }

  /// 일정 수정 (22)
  static void updateEvent(Event event) {
    events.value = [for (final e in events.value) e.id == event.id ? event : e];
  }

  /// 일정 삭제 (21)
  static void deleteEvent(String eventId) {
    events.value = events.value.where((e) => e.id != eventId).toList();
  }

  /// AI 제안 승인 (24) — 제안대로 업무를 바꾸고 제안을 "승인됨"으로 표시한다.
  /// 팀장만 승인할 수 있다 (화면에서 막는다).
  static void approveSuggestion(String suggestionId) {
    final suggestion = suggestions.value.where((s) => s.id == suggestionId).firstOrNull;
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
      updateTask(updated);
    }
    _setSuggestionStatus(suggestion, SuggestionStatus.approved);
    // TODO(Firebase 연결 후): 바뀐 담당자에게 서버가 알림을 보낸다. 지금은 내 알림 목록에 예시로 넣는다.
    final change = suggestion.changes.where((c) => c.field == 'assigneeId').firstOrNull;
    addNotification(
      NotificationType.change,
      'AI 제안을 승인했어요',
      ['변경', if (change != null) '담당자 ${change.before} → ${change.after}', '방금'].join(' · '),
      link: '/tasks/${suggestion.taskId}',
    );
  }

  /// AI 제안 거절 (24 취소와는 다르게, 다시 보이지 않게 할 때)
  static void rejectSuggestion(String suggestionId) {
    final suggestion = suggestions.value.where((s) => s.id == suggestionId).firstOrNull;
    if (suggestion != null) _setSuggestionStatus(suggestion, SuggestionStatus.rejected);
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
            ? TeamMember(uid: m.uid, name: m.name, preferredRoles: roles, tools: m.tools, joinedAt: m.joinedAt)
            : m,
    ];
  }

  /// 내 개인 일정 내용 공개 켜기·끄기 (25 "일정 내용 공개")
  static void setMyEventsPublic(bool isPublic) {
    TempStore.showEventDetails.value = isPublic;
    events.value = [
      for (final e in events.value)
        e.ownerId == myUid && !e.isTeamEvent
            ? Event(
                id: e.id,
                title: e.title,
                type: e.type,
                ownerId: e.ownerId,
                startAt: e.startAt,
                endAt: e.endAt,
                allDay: e.allDay,
                repeat: e.repeat,
                isPublic: isPublic,
                location: e.location,
                memo: e.memo,
                createdBy: e.createdBy,
              )
            : e,
    ];
  }

  /// 알림 하나 읽음으로 (26에서 눌렀을 때)
  static void markRead(String id) {
    notifications.value = [for (final n in notifications.value) n.id == id ? _read(n) : n];
  }

  /// 모두 읽음 (26 "모두 읽음")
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

  /// 앱 안에서 알림 하나 만들기 (승인·평가 완료·기준 변경 때 예시로 쓰임)
  /// TODO(Firebase 연결 후): 알림은 서버(Cloud Function)가 만들어 보내고, 앱은 읽기만 한다.
  static void addNotification(NotificationType type, String title, String body, {String? link}) {
    if (type != NotificationType.deadline && type != NotificationType.overdue &&
        !TempStore.notifyTeamChanges.value) {
      return; // 마이페이지에서 팀 변경·피드백 알림을 껐으면 만들지 않는다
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
