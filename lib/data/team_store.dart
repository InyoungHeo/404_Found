import 'package:flutter/foundation.dart';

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

  /// 안 읽은 알림 수 (팀 홈 종 위 숫자). TODO(묶음 ⑤): 알림 목록에서 계산
  static final ValueNotifier<int> unreadCount = ValueNotifier(2);

  /// 여러 값 중 하나라도 바뀌면 화면을 다시 그릴 때 쓴다.
  /// 사용 예: `ListenableBuilder(listenable: TeamStore.all, builder: ...)`
  static final Listenable all = Listenable.merge(
      [team, members, tasks, events, submissions, suggestions, unreadCount]);

  // ───────────── 읽기 ─────────────

  /// 팀 목록(03-1)에서 고른 팀을 연다.
  /// 지금은 이름·과목·마감만 바꾸고, 업무·일정은 예시 데이터를 그대로 보여 준다.
  static void openTeam(Team selected) {
    team.value = selected;
    // 내가 이 팀에서 고른 역할(06-1)이 있으면 내 선호 역할로 쓴다.
    final roles = TempStore.teamRoles[selected.id] ?? TempStore.myRoles.value;
    members.value = sampleMembers(roles);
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
}
