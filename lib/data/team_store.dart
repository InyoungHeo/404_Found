import 'dart:async';

import 'package:flutter/foundation.dart';

import '../logic/schedule_logic.dart';
import '../logic/task_logic.dart';
import '../utils/date_utils.dart';
import '../models/models.dart';
import '../services/comment_service.dart';
import '../services/evaluation_service.dart';
import '../services/event_service.dart';
import '../services/notification_service.dart';
import '../services/post_service.dart';
import '../services/schedule_service.dart';
import '../services/submission_service.dart';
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
/// - 업무별 Firestore 실시간 구독: 피드백 댓글(comments), 과제물(submissions), AI 평가(evaluations)
///   (과제물 PDF 파일 자체는 Firebase Storage)
/// - 팀 게시판 글(posts) 실시간 구독, 글별 댓글은 27-2 화면이 열려 있을 때만 구독
/// - 아직 앱 메모리(예시 데이터 스위치에 따라 빈 값): 평가 기준·AI 제안·앱 안 알림
///   TODO(Firebase 연결 후): 위 항목도 Firestore 구독으로 바꾼다. 화면 파일은 고치지 않아도 된다.
class TeamStore {
  TeamStore._();

  /// 현재 선택한 팀의 팀원 실시간 구독
  static StreamSubscription<List<TeamMember>>? _membersSub;

  /// 현재 선택한 팀의 업무 실시간 구독
  static StreamSubscription<List<Task>>? _tasksSub;

  /// 현재 선택한 팀의 일정 실시간 구독 (teams/{teamId}/events)
  static StreamSubscription<List<Event>>? _eventsSub;

  /// 현재 선택한 팀의 게시글 실시간 구독 (teams/{teamId}/posts)
  static StreamSubscription<List<Post>>? _postsSub;

  /// 업무별 피드백 댓글 실시간 구독 {업무 id: 구독} (teams/{teamId}/tasks/{taskId}/comments)
  /// 업무 목록이 바뀔 때마다 새 업무는 구독을 시작하고, 지워진 업무는 끊는다.
  static final Map<String, StreamSubscription<List<FeedbackComment>>> _commentSubs = {};

  /// 업무별 과제물 실시간 구독 {업무 id: 구독} (teams/{teamId}/tasks/{taskId}/submissions)
  static final Map<String, StreamSubscription<List<Submission>>> _submissionSubs = {};

  /// 업무별 AI 평가 결과 실시간 구독 {업무 id: 구독} (teams/{teamId}/tasks/{taskId}/evaluations)
  static final Map<String, StreamSubscription<List<AiEvaluation>>> _evaluationSubs = {};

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
  /// Firestore teams/{teamId}/tasks/{taskId}/submissions를 실시간으로 받아 채운다 (_syncTaskSubs).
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
  /// Firestore teams/{teamId}/tasks/{taskId}/evaluations를 실시간으로 받아 채운다 (_syncTaskSubs).
  static final ValueNotifier<Map<String, List<AiEvaluation>>> evaluations =
      ValueNotifier(sampleEvaluations());

  /// 업무별 피드백 댓글 {업무 id: [댓글 …]} (12-2)
  /// Firestore teams/{teamId}/tasks/{taskId}/comments를 실시간으로 받아 채운다 (_syncTaskSubs).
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

  /// 팀 게시판 글 (Firestore teams/{teamId}/posts 실시간, 최신 글이 앞) — 08 최근 글, 27 게시판
  static final ValueNotifier<List<Post>> posts = ValueNotifier(<Post>[]);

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
    posts,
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

    _postsSub?.cancel();
    _postsSub = null;
    posts.value = <Post>[];

    _cancelTaskSubs();
    _submissionFiles.clear();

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

  // ───────────── 25 팀 나가기 · 팀 삭제 ─────────────

  /// 지금 연 팀에서 나간다 (팀원만). 끝나면 팀 안 데이터를 비운다 → 화면은 03 팀 목록으로.
  static Future<void> leaveCurrentTeam() async {
    await TeamService.leaveTeam(team.value);
    reset();
  }

  /// 지금 연 팀을 삭제한다 (팀장만). 하위 데이터는 서버가 정리한다.
  static Future<void> deleteCurrentTeam() async {
    await TeamService.deleteTeam(team.value);
    reset();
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

    // 이전 업무 구독 종료 (그 업무들의 댓글·과제물·평가 구독도 같이)
    _tasksSub?.cancel();
    tasks.value = <Task>[];
    _cancelTaskSubs();
    _submissionFiles.clear();
    if (!useSampleData) {
      // 예시 데이터 모드에서는 예시 댓글·과제물·평가를 그대로 둔다
      comments.value = <String, List<FeedbackComment>>{};
      submissions.value = <String, List<Submission>>{};
      evaluations.value = <String, List<AiEvaluation>>{};
    }

    // 새 팀 업무 목록 실시간 조회
    _tasksSub = TaskService.watchTasks(selected.id).listen(
      (teamTasks) {
        if (team.value.id != selected.id) {
          return;
        }

        tasks.value = teamTasks;
        // 업무가 생기거나 지워지면 댓글·과제물·평가 구독도 맞춘다
        _syncTaskSubs(selected.id, teamTasks);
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

    // 이전 팀 게시글 구독 종료 → 새 팀 게시글 실시간 조회 (teams/{teamId}/posts)
    _postsSub?.cancel();
    posts.value = <Post>[];
    _postsSub = PostService.watchPosts(selected.id).listen(
      (teamPosts) {
        if (team.value.id != selected.id) return; // 그새 다른 팀을 열었으면 무시
        posts.value = teamPosts;
      },
      onError: (Object error) {
        debugPrint('게시글 불러오기 오류: $error');
      },
    );

    // 팀 일정이 도착하기 전에도 내 시간표는 먼저 보이게
    syncMySchedule();
  }

  /// 업무 목록에 맞춰 업무별 댓글·과제물·AI 평가 구독을 시작하거나 끊는다.
  /// - 12 과제물 화면, 23 AI 도우미 "미해결 피드백 수" → 댓글
  /// - 12 과제물 화면, 14 AI 평가 중 → 과제물
  /// - 15 결과, 16·18·19 지표, 23 AI 도우미 → AI 평가
  static void _syncTaskSubs(String teamId, List<Task> teamTasks) {
    if (useSampleData) return; // 예시 데이터 모드에서는 예시 값을 그대로 쓴다
    final ids = {for (final t in teamTasks) t.id};

    _syncSubs<FeedbackComment>(
      subs: _commentSubs,
      target: comments,
      ids: ids,
      teamId: teamId,
      watch: (taskId) => CommentService.watchComments(teamId, taskId),
      label: '댓글',
    );
    _syncSubs<Submission>(
      subs: _submissionSubs,
      target: submissions,
      ids: ids,
      teamId: teamId,
      watch: (taskId) => SubmissionService.watchSubmissions(teamId, taskId),
      label: '과제물',
    );
    _syncSubs<AiEvaluation>(
      subs: _evaluationSubs,
      target: evaluations,
      ids: ids,
      teamId: teamId,
      watch: (taskId) => EvaluationService.watchEvaluations(teamId, taskId),
      label: 'AI 평가',
    );
  }

  /// 업무별 구독 하나를 맞추는 공통 함수 (댓글·과제물·평가가 같은 방식이라 한 곳에 모았다).
  /// - 지워진 업무: 구독을 끊고 그 업무 값을 뺀다
  /// - 새 업무: 실시간 구독을 시작해서 받은 목록을 target[업무 id]에 넣는다
  static void _syncSubs<T>({
    required Map<String, StreamSubscription<List<T>>> subs,
    required ValueNotifier<Map<String, List<T>>> target,
    required Set<String> ids,
    required String teamId,
    required Stream<List<T>> Function(String taskId) watch,
    required String label,
  }) {
    for (final id in subs.keys.where((id) => !ids.contains(id)).toList()) {
      subs.remove(id)?.cancel();
      target.value = {...target.value}..remove(id);
    }

    for (final id in ids.where((id) => !subs.containsKey(id))) {
      subs[id] = watch(id).listen(
        (list) {
          if (team.value.id != teamId) return; // 그새 다른 팀을 열었으면 무시
          target.value = {...target.value, id: list};
        },
        onError: (Object error) {
          debugPrint('$label 불러오기 오류: $error');
        },
      );
    }
  }

  /// 업무별 구독(댓글·과제물·평가)을 모두 끊는다 (팀을 바꾸거나 로그아웃할 때)
  static void _cancelTaskSubs() {
    for (final subs in <Map<String, StreamSubscription<Object?>>>[
      _commentSubs,
      _submissionSubs,
      _evaluationSubs,
    ]) {
      for (final sub in subs.values) {
        sub.cancel();
      }
      subs.clear();
    }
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

  /// uid → 화면에 보일 이름 (담당자를 비운 업무는 '미배정', 팀원이 아니면 '알 수 없음')
  static String memberName(String uid) =>
      uid.isEmpty ? '미배정' : (memberById(uid)?.name ?? '알 수 없음');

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
  /// 방금 저장한 평가는 서버 시각이 오기 전까지 createdAt이 비어 있어서 "지금"으로 본다 (맨 뒤 = 최신).
  static List<AiEvaluation> evaluationsOf(String taskId) {
    final justNow = DateTime.now();
    return [...?evaluations.value[taskId]]..sort(
        (a, b) => (a.createdAt ?? justNow).compareTo(b.createdAt ?? justNow),
      );
  }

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

  /// 업무 수정 (10 업무 수정, 09 완료 체크, 24 AI 제안 승인)
  /// 저장한 뒤 담당자·마감이 바뀌었으면 관련 팀원 알림함에 "변경" 알림을 넣는다 (_notifyTaskChange).
  static Future<void> updateTask(Task task) async {
    final before = taskById(task.id); // 바뀌기 전 (비교용)
    await TaskService.updateTask(teamId: team.value.id, task: task);
    if (before != null) {
      // 알림은 덤이라, 실패해도 업무 저장은 성공으로 둔다
      _notifyTaskChange(before, task).catchError((Object e) {
        debugPrint('변경 알림 보내기 오류: $e');
      });
    }
  }

  /// 담당자·마감 변경 알림 (26 알림함에만, 푸시 없음). 바꾼 사람 본인에게는 보내지 않는다.
  /// - 담당자가 바뀜 → 새 담당자: "담당자가 됐어요" / 원래 담당자: "담당자가 ○○로 바뀌었어요"
  /// - 마감이 바뀜 → 지금 담당자: "마감이 ○○로 바뀌었어요" (새 담당자면 위 알림에 마감도 같이 적는다)
  static Future<void> _notifyTaskChange(Task before, Task after) async {
    final assigneeChanged = before.assigneeId != after.assigneeId;
    final dueChanged = before.dueAt != after.dueAt;
    if (!assigneeChanged && !dueChanged) return; // 완료 체크·제목 수정 등은 알림 없음

    final teamId = team.value.id;
    final link = '/tasks/${after.id}';
    final due = formatMonthDayWeekdayTime(after.dueAt);
    final body = '변경 · ${team.value.name} · ${memberName(myUid)}님이 바꿨어요';
    final sends = <Future<void>>[];

    if (assigneeChanged) {
      sends.add(NotificationService.sendChangeNotice(
        toUid: after.assigneeId,
        teamId: teamId,
        title: '[${after.title}] 담당자가 됐어요 · 마감 $due',
        body: body,
        link: link,
      ));
      sends.add(NotificationService.sendChangeNotice(
        toUid: before.assigneeId,
        teamId: teamId,
        title: '[${after.title}] 담당자가 ${memberName(after.assigneeId)}(으)로 바뀌었어요',
        body: body,
        link: link,
      ));
    } else if (dueChanged) {
      sends.add(NotificationService.sendChangeNotice(
        toUid: after.assigneeId,
        teamId: teamId,
        title: '[${after.title}] 마감이 $due로 바뀌었어요',
        body: body,
        link: link,
      ));
    }
    await Future.wait(sends);
  }

  /// 업무 삭제 (11 ··· 메뉴)
  static Future<void> deleteTask(String taskId) async {
    await TaskService.deleteTask(teamId: team.value.id, taskId: taskId);
  }

  /// 완료 ↔ 할 일 바꾸기 (09 동그라미 체크)
  /// 완료하면 완료 시각을 적고, 되돌리면 지운다. (마감 준수율 계산에 쓴다)
  /// 담당자 본인만 바꿀 수 있다 (화면에서 막고, 여기서도 한 번 더 막는다).
  static Future<void> toggleDone(String taskId) async {
    final task = taskById(taskId);
    if (task == null) return;
    if (task.assigneeId != myUid) {
      debugPrint('완료 체크는 담당자만 할 수 있어요: $taskId');
      return;
    }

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
            assignmentType: task.assignmentType,
          )
        // 완료 시각은 실제 지금 시각으로 저장한다.
        // (예시 날짜 today=10/21을 쓰면 완료 날짜가 항상 10/21이 되어 마감 준수율이 틀려진다)
        : task.copyWith(status: TaskStatus.done, completedAt: DateTime.now());

    await updateTask(updated);
  }

  // ───────────── 과제물 · 피드백 · 평가 (12~15) — Firestore + Storage 저장 ─────────────
  // 저장하면 업무별 실시간 구독(_syncTaskSubs)이 새 목록을 받아 화면이 저절로 바뀐다.

  /// 이 기기에서 올렸거나 내려받은 PDF 내용 (과제물 id → 파일).
  /// 14 AI 평가에서 같은 파일을 또 내려받지 않으려고 잠깐 기억해 둔다 (앱을 끄면 사라지고, 그때는 다시 내려받는다).
  static final Map<String, Uint8List> _submissionFiles = {};

  /// 과제물 PDF 내용 가져오기 (14 AI 평가 중)
  /// 이 기기에 있으면 바로 쓰고, 없으면 Storage에서 내려받는다.
  /// 파일이 Storage에 없으면(예시 과제물 등) null. 인터넷 문제 등은 오류를 던진다.
  static Future<Uint8List?> loadSubmissionFile(Submission submission) async {
    final cached = _submissionFiles[submission.id];
    if (cached != null) return cached;
    final bytes = await SubmissionService.download(submission.storagePath);
    if (bytes != null) _submissionFiles[submission.id] = bytes;
    return bytes;
  }

  /// 과제물 올리기 (12 "과제물 올리기", 12-2 "새 버전 올리기")
  ///
  /// 과제물 화면에서 file_picker로 고른 PDF(fileName, bytes)를 받아
  /// Storage에 파일을, Firestore에 파일 정보를 저장한다.
  /// onProgress: 올라가는 정도 (0.0 ~ 1.0) — 12 화면의 진행 막대에 쓴다.
  ///
  /// 버전 = 지금까지 쓴 가장 큰 버전 + 1.
  /// 지운 버전에 달린 댓글은 남아 있으므로, 그 번호는 다시 쓰지 않는다
  /// (v2를 지우고 새로 올리면 v2가 아니라 v3 — 옛 v2 댓글이 새 파일에 붙어 보이지 않게).
  static Future<Submission> addSubmission(
    String taskId, {
    required String fileName,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    var maxVersion = 0;
    for (final s in submissionsOf(taskId)) {
      if (s.version > maxVersion) maxVersion = s.version;
    }
    for (final c in comments.value[taskId] ?? const <FeedbackComment>[]) {
      final v = c.submissionVersion ?? 0;
      if (v > maxVersion) maxVersion = v;
    }
    final version = maxVersion + 1;

    final submission = await SubmissionService.upload(
      teamId: team.value.id,
      taskId: taskId,
      version: version,
      fileName: fileName,
      bytes: bytes,
      onProgress: onProgress,
    );
    // 방금 올린 파일은 기억해 둔다 (바로 AI 평가를 받을 때 다시 내려받지 않게)
    _submissionFiles[submission.id] = bytes;
    return submission;
  }

  /// 과제물 한 버전 삭제 (12-5 "삭제") — 내가 올린 과제물만 (화면에서 확인, 보안 규칙도 확인)
  /// 그 버전의 AI 평가와 PDF 파일이 같이 지워지고, 피드백 댓글은 남는다.
  static Future<void> deleteSubmission(String taskId, Submission submission) async {
    await SubmissionService.deleteVersion(
      teamId: team.value.id,
      taskId: taskId,
      submission: submission,
    );
    _submissionFiles.remove(submission.id);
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
    // Firestore에 저장하면 실시간 구독(_syncTaskSubs)으로 화면에 바로 들어온다.
    await CommentService.addComment(
      teamId: team.value.id,
      taskId: taskId,
      text: text,
      isChangeRequest: isChangeRequest,
      submissionVersion: submissionVersion,
      parentId: parentId,
    );
  }

  /// 내 댓글 삭제 (12-6 "삭제" → 12-7 확인)
  /// Firestore에서 지우면 실시간 구독으로 내 화면·팀원 화면에서 바로 사라진다.
  static Future<void> deleteComment(String taskId, String commentId) async {
    await CommentService.deleteComment(
      teamId: team.value.id,
      taskId: taskId,
      commentId: commentId,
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
  /// GeminiService().evaluate 결과를 Firestore(teams/{teamId}/tasks/{taskId}/evaluations)에 저장한다.
  /// 저장하면 실시간 구독이 바로 받아서 15 결과·16~19 지표에 보인다 (팀원 화면에도).
  static Future<void> addEvaluation(String taskId, AiEvaluation evaluation) async {
    await EvaluationService.addEvaluation(
      teamId: team.value.id,
      taskId: taskId,
      evaluation: evaluation,
    );

    addNotification(
      NotificationType.evaluation,
      'AI 평가가 끝났어요 · ${evaluation.totalScore}점',
      'AI · [${taskById(taskId)?.title ?? '업무'}] · 방금',
      link: '/tasks/$taskId/result?v=${evaluation.submissionVersion}',
    );
  }

  // ───────────── 팀 게시판 (27) — Firestore 저장 ─────────────
  // 저장하면 실시간 구독(watchPosts)이 새 목록을 받아 08 홈·27 게시판이 저절로 바뀐다.

  /// id로 게시글 찾기 (없으면 null — 지워졌거나 아직 안 받아 옴)
  static Post? postById(String id) {
    for (final p in posts.value) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// 글쓰기 (27-1 "올리기")
  static Future<void> addPost({
    required PostCategory category,
    required String title,
    required String body,
    String? taskId,
  }) async {
    await PostService.addPost(
      teamId: team.value.id,
      category: category,
      title: title,
      body: body,
      taskId: taskId,
    );
  }

  /// 이슈 상태 바꾸기 (27-2) — 팀원 누구나
  static Future<void> setPostStatus(String postId, IssueStatus status) async {
    await PostService.setStatus(teamId: team.value.id, postId: postId, status: status);
  }

  /// 글 삭제 (27-2 ··· → 삭제) — 쓴 사람만 (화면에서 막고, 보안 규칙도 막는다)
  static Future<void> deletePost(String postId) async {
    await PostService.deletePost(teamId: team.value.id, postId: postId);
  }

  /// 그 글의 댓글 실시간 (27-2 글 상세 화면이 열려 있을 때만 구독)
  static Stream<List<PostComment>> watchPostComments(String postId) =>
      PostService.watchComments(team.value.id, postId);

  /// 게시글 댓글 쓰기 (27-2 아래 입력칸)
  static Future<void> addPostComment(String postId, String text) async {
    await PostService.addComment(teamId: team.value.id, postId: postId, text: text);
  }

  /// 게시글 댓글 삭제 (내 댓글만)
  static Future<void> deletePostComment(String postId, String commentId) async {
    await PostService.deleteComment(
      teamId: team.value.id,
      postId: postId,
      commentId: commentId,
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
    teamId: n.teamId,
    taskId: n.taskId,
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
