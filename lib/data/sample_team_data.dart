/// 예시(가짜) 팀 데이터 보관함 + 예시 데이터 스위치.
///
/// ── 이 파일의 두 부분 ──
/// 1. 맨 위 `sample…()` 함수들 (앱이 쓰는 입구)
///    TeamStore(lib/data/team_store.dart)는 앱을 켤 때·로그아웃할 때 이 함수들로 처음 값을 채운다.
///    스위치 [useSampleData]가 꺼져 있으면(기본) 빈 값을 돌려줘서 08~26 화면이 **빈 상태**로 시작한다.
///    → Firestore를 연결할 때 진짜 데이터와 가짜 데이터(팀원 B·C, 업무 t1~t16, 10/21)가 섞이지 않게 하려는 것.
/// 2. 아래 `demo…()` 함수들 (원래 예시 데이터 그대로 보관)
///    피그마 숫자와 맞춘 예시 데이터. 지우지 않는다.
///    - 테스트(test/*_logic_test.dart)가 항상 이 데이터로 계산 규칙을 확인한다 (스위치와 상관없음).
///    - 스위치를 켜면 앱에서도 예전처럼 이 데이터가 보인다.
///
/// TODO(DB 연결 끝난 뒤): 업무·일정·평가가 모두 Firestore로 바뀌면
///   team_store.dart에서 sample…() 호출을 지우고, demo…()는 test 폴더로 옮겨도 된다.
///
/// 피그마 "예시 숫자 기준"과 맞춘 값 (디자인_피그마.md, demo…() 기준):
/// - 업무 16개 중 7개 완료 → 팀 홈 진행률 44%
/// - 팀원별 완료 / 전체: 나 3/7, 팀원 B 2/4, 팀원 C 2/5
/// - 남은 업무: 나 4 · 팀원 B 2 · 팀원 C 3
/// - 마감 준수율: 기한 안 6 ÷ 완료 7 = 86% (팀원 C만 1건 늦음)
/// - 오늘 = 2026-10-21 (수)
library;

import '../models/models.dart';

// ═════════════ 1. 예시 데이터 스위치 + 앱이 쓰는 입구 ═════════════

/// 예시 데이터 스위치.
/// - false (기본): 08~26 화면이 빈 상태 + 실제 오늘 날짜로 시작한다. (DB 연결·실제 사용)
/// - true: 피그마와 같은 예시 데이터 + 오늘 = 2026-10-21로 보인다. (예전 화면 확인용)
const bool useSampleData = false;

/// 앱이 쓰는 "오늘". 스위치가 꺼져 있으면 진짜 오늘, 켜져 있으면 10/21.
/// (TeamStore.today가 이 값을 쓴다)
DateTime get sampleToday => useSampleData ? demoToday : DateTime.now();

/// 처음 열린 팀 (팀 목록에서 팀을 고르기 전 자리값). 꺼져 있으면 빈 팀.
Team sampleTeamInfo() => useSampleData
    ? demoTeamInfo()
    : const Team(id: '', name: '', ownerId: '', memberIds: [], inviteCode: '');

/// 팀원 목록. 꺼져 있으면 빈 목록 (진짜 팀원은 Firestore members에서 온다)
List<TeamMember> sampleMembers(List<String> myRoles) =>
    useSampleData ? demoMembers(myRoles) : const [];

/// 업무 목록. 꺼져 있으면 빈 목록
List<Task> sampleTasks() => useSampleData ? demoTasks() : const [];

/// 일정 목록. 꺼져 있으면 빈 목록 (07에서 입력한 내 일정은 TeamStore가 따로 넣어 준다)
List<Event> sampleEvents() => useSampleData ? demoEvents() : const [];

/// 업무별 과제물. 꺼져 있으면 비어 있음
Map<String, List<Submission>> sampleSubmissions() =>
    useSampleData ? demoSubmissions() : const {};

/// AI 제안. 꺼져 있으면 비어 있음
List<AiSuggestion> sampleSuggestions() => useSampleData ? demoSuggestions() : const [];

/// 평가 기준. 꺼져 있어도 비우지 않는다 — 13 평가 기준·15 평가 결과 화면은 기준이 최소 하나 있어야 동작한다.
/// 그래서 기본 항목 3개만 있는 v1으로 시작한다 (비중 합 100). 팀원 누구나 13에서 바꿀 수 있다.
Criteria sampleCriteria() => useSampleData ? demoCriteria() : defaultCriteria();

/// 업무별 AI 평가 결과. 꺼져 있으면 비어 있음
Map<String, List<AiEvaluation>> sampleEvaluations() =>
    useSampleData ? demoEvaluations() : const {};

/// 업무별 피드백 댓글. 꺼져 있으면 비어 있음
Map<String, List<FeedbackComment>> sampleComments() =>
    useSampleData ? demoComments() : const {};

/// 알림. 꺼져 있으면 비어 있음
List<AppNotification> sampleNotifications() =>
    useSampleData ? demoNotifications() : const [];

/// 새 팀의 기본 평가 기준 v1: 기본 항목 3개 (문제 정의 40 · 분석 과정 30 · 결과 해석 30)
Criteria defaultCriteria() => const Criteria(
      version: 1,
      items: [
        CriteriaItem(name: '문제 정의', description: '분석 목적이 분명한가', weight: 40),
        CriteriaItem(name: '분석 과정', description: '방법과 절차가 드러나는가', weight: 30),
        CriteriaItem(name: '결과 해석', description: '근거와 함께 해석했는가', weight: 30),
      ],
    );

// ═════════════ 2. 원래 예시 데이터 (보관용 — 테스트·스위치 켰을 때) ═════════════

/// 예시 데이터의 "오늘". 피그마 화면이 모두 이 날짜 기준이다.
final DateTime demoToday = DateTime(2026, 10, 21, 9);

/// 날짜를 짧게 쓰기 위한 도우미: d(10, 26, 23, 59) → 2026-10-26 23:59
DateTime _d(int month, int day, [int hour = 23, int minute = 59]) =>
    DateTime(2026, month, day, hour, minute);

/// 예시 팀 (팀장 = 팀원 C)
Team demoTeamInfo() => Team(
      id: 'demo-team',
      name: '404_FOUND',
      course: '데이터사이언스 캡스톤',
      ownerId: 'c',
      memberIds: const ['me', 'b', 'c'],
      inviteCode: 'A7K2Q9',
      finalDueAt: DateTime(2026, 12, 11),
    );

/// 예시 팀원 3명. 순서 = 달력 점·차트 색 순서 (나 남색, 팀원 B 진청, 팀원 C 연파랑)
List<TeamMember> demoMembers(List<String> myRoles) => [
      TeamMember(
        uid: 'me',
        name: '나',
        // 온보딩(06)에서 고른 역할이 있으면 그것을, 없으면 예시 역할을 쓴다.
        preferredRoles: myRoles.isNotEmpty ? myRoles : const ['자료 검색·수집', '보고서 작성'],
        tools: const ['Notion', 'Word'],
      ),
      const TeamMember(
        uid: 'b',
        name: '팀원 B',
        preferredRoles: ['데이터 시각화', '데이터 수집·정제'],
        tools: ['Python', 'Excel'],
      ),
      const TeamMember(
        uid: 'c',
        name: '팀원 C',
        preferredRoles: ['PPT 제작', '발표'],
        tools: ['PowerPoint', 'Figma'],
      ),
    ];

/// 예시 업무 16개 (Firestore: teams/{teamId}/tasks)
List<Task> demoTasks() => [
      // ── 나: 7개 (완료 3) ──
      Task(id: 't1', title: '설문 문항 정리', assigneeId: 'me', dueAt: _d(10, 21),
          description: '설문 문항 15개를 주제별로 묶고 중복 문항을 정리한다.'),
      Task(id: 't2', title: '데이터 시각화 초안', assigneeId: 'me', dueAt: _d(10, 22),
          description: '설문 결과를 막대·원 그래프로 그린 초안을 만든다.'),
      Task(id: 't3', title: '자료 조사 정리', assigneeId: 'me', dueAt: _d(10, 23),
          description: '선행 연구와 기사 자료를 표로 정리한다. 출처를 모두 적는다.'),
      Task(id: 't4', title: '발표 대본 작성', assigneeId: 'me', dueAt: _d(10, 30)),
      Task(id: 't5', title: '주제 선정', assigneeId: 'me', dueAt: _d(10, 5),
          status: TaskStatus.done, completedAt: _d(10, 4, 20, 0)),
      Task(id: 't6', title: '역할 분담', assigneeId: 'me', dueAt: _d(10, 7),
          status: TaskStatus.done, completedAt: _d(10, 7, 12, 0)),
      Task(id: 't7', title: '선행 연구 조사', assigneeId: 'me', dueAt: _d(10, 14),
          status: TaskStatus.done, completedAt: _d(10, 13, 22, 0)),

      // ── 팀원 B: 4개 (완료 2) ──
      // t8 = 피그마 11 업무 상세 · 12 과제물의 예시 업무 (마감 10/26 (월) 23:59, D-5)
      Task(id: 't8', title: '보고서 초안 작성', assigneeId: 'b', dueAt: _d(10, 26),
          description: '조사 결과를 바탕으로 5쪽 이내 보고서 초안을 쓴다.\n'
              '교수님 강조사항: 데이터 출처를 표마다 적고, 결론에 한계점을 포함할 것.'),
      Task(id: 't9', title: '참고문헌 정리', assigneeId: 'b', dueAt: _d(10, 27)),
      Task(id: 't10', title: '데이터 수집', assigneeId: 'b', dueAt: _d(10, 12),
          status: TaskStatus.done, completedAt: _d(10, 11, 18, 0)),
      Task(id: 't11', title: '설문 배포', assigneeId: 'b', dueAt: _d(10, 16),
          status: TaskStatus.done, completedAt: _d(10, 16, 10, 0)),

      // ── 팀원 C: 5개 (완료 2, 그중 1개는 마감 지나서 완료) ──
      Task(id: 't12', title: '중간 발표 준비', assigneeId: 'c', dueAt: _d(10, 24)),
      Task(id: 't13', title: '발표 자료 디자인', assigneeId: 'c', dueAt: _d(10, 29)),
      Task(id: 't14', title: '최종 검토', assigneeId: 'c', dueAt: _d(11, 5)),
      Task(id: 't15', title: '프로젝트 계획서', assigneeId: 'c', dueAt: _d(10, 10),
          status: TaskStatus.done, completedAt: _d(10, 9, 21, 0)),
      Task(id: 't16', title: '데이터 전처리', assigneeId: 'c', dueAt: _d(10, 17),
          status: TaskStatus.done, completedAt: _d(10, 19, 15, 0)), // 2일 늦음
    ];

/// 하루 종일 일정 도우미 (시작일 0시 ~ 끝날 23:59)
Event _allDay(String id, String title, String owner, int m1, int d1, int m2, int d2) => Event(
      id: id,
      title: title,
      type: EventType.personal,
      ownerId: owner,
      startAt: DateTime(2026, m1, d1),
      endAt: DateTime(2026, m2, d2, 23, 59),
      allDay: true,
    );

/// 시간이 있는 개인 일정 도우미
Event _personal(String id, String title, String owner, int day, int h1, int h2) => Event(
      id: id,
      title: title,
      type: EventType.personal,
      ownerId: owner,
      startAt: DateTime(2026, 10, day, h1),
      endAt: DateTime(2026, 10, day, h2),
    );

/// 예시 일정 (10월) — 피그마 20 달력과 같다.
/// - 팀 일정: 7·21·28일
/// - 나: 9·14~16(시험기간)·22·27일
/// - 팀원 B: 20~24(하루 종일)·29일
/// - 팀원 C: 15·22·30일
/// 개인 일정은 기본이 "내용 비공개"(isPublic: false)다.
List<Event> demoEvents() => [
      Event(id: 'e-t07', title: '주제 발표 리허설', type: EventType.team, ownerId: 'c',
          startAt: DateTime(2026, 10, 7, 16), endAt: DateTime(2026, 10, 7, 17),
          location: '공학관 301호'),
      Event(id: 'e-t21', title: '자료 공유 회의', type: EventType.team, ownerId: 'c',
          startAt: DateTime(2026, 10, 21, 18), endAt: DateTime(2026, 10, 21, 19),
          location: '학생회관 2층 스터디룸', memo: '각자 조사한 자료를 5분씩 공유해요.'),
      Event(id: 'e-t28', title: '중간 점검 회의', type: EventType.team, ownerId: 'c',
          startAt: DateTime(2026, 10, 28, 19), endAt: DateTime(2026, 10, 28, 20),
          location: '온라인 (Zoom)'),
      // 나
      _personal('e-me09', '동아리 모임', 'me', 9, 18, 20),
      _allDay('e-me14', '중간고사', 'me', 10, 14, 10, 16),
      _personal('e-me22', '스터디', 'me', 22, 19, 21),
      _personal('e-me27', '알바', 'me', 27, 17, 21),
      // 팀원 B
      _allDay('e-b20', '시험기간', 'b', 10, 20, 10, 24),
      _personal('e-b29', '개인 일정', 'b', 29, 13, 15),
      // 팀원 C
      _personal('e-c15', '개인 일정', 'c', 15, 10, 12),
      _personal('e-c22', '개인 일정', 'c', 22, 14, 16),
      _personal('e-c30', '개인 일정', 'c', 30, 18, 20),
    ];

/// 예시 과제물: 보고서 초안 작성(t8)에 v1, v2를 올려 둔 상태
Map<String, List<Submission>> demoSubmissions() => {
      't8': [
        Submission(id: 's-t8-1', version: 1, fileName: '보고서_v1.pdf',
            storagePath: 'teams/demo-team/tasks/t8/v1.pdf', uploadedBy: 'b',
            sizeBytes: 1900000, pageCount: 4, uploadedAt: DateTime(2026, 10, 19, 21, 10)),
        Submission(id: 's-t8-2', version: 2, fileName: '보고서_v2.pdf',
            storagePath: 'teams/demo-team/tasks/t8/v2.pdf', uploadedBy: 'b',
            sizeBytes: 2200000, pageCount: 8, uploadedAt: DateTime(2026, 10, 20, 21, 30)),
      ],
    };

/// 예시 AI 제안 (08 팀 홈 카드 → 24 AI 제안 승인)
List<AiSuggestion> demoSuggestions() => const [
      AiSuggestion(
        id: 'sg1',
        taskId: 't3',
        summary: '나에게 업무가 몰려 있어요. [자료 조사 정리]를 팀원 B에게 넘길까요?',
        changes: [
          SuggestionChange(
              field: 'assigneeId', label: '담당자', before: '나', after: '팀원 B', value: 'b'),
          SuggestionChange(
              field: 'dueAt', label: '마감', before: '10/23 (금)', after: '10/27 (화)',
              value: '2026-10-27T23:59:00'),
        ],
        reasons: [
          '나에게 남은 업무가 4개로 가장 많아요',
          '팀원 B의 선호 역할이 "데이터 시각화"예요',
          '팀원 B는 10/20~24에 일정이 있어 마감을 미뤘어요',
        ],
      ),
    ];

// ───────────── 평가 기준 · AI 평가 · 피드백 (12~15, 18~19) ─────────────

/// 예시 평가 기준 v2 (13 평가 기준 설정): 기본 3개 + 교수님 2개
Criteria demoCriteria() => Criteria(
      version: 2,
      updatedBy: 'c',
      updatedAt: DateTime(2026, 10, 12, 14, 0),
      items: const [
        CriteriaItem(name: '문제 정의', description: '분석 목적이 분명한가', weight: 25),
        CriteriaItem(name: '분석 과정', description: '방법과 절차가 드러나는가', weight: 20),
        CriteriaItem(name: '결과 해석', description: '근거와 함께 해석했는가', weight: 15),
        CriteriaItem(
            name: '데이터 출처', description: '출처를 밝혔는가', weight: 15, kind: CriteriaKind.requirement),
        CriteriaItem(
            name: '한계점 서술', description: '한계와 보완점을 썼는가', weight: 25, kind: CriteriaKind.requirement),
      ],
    );

/// 모든 항목에 같은 점수를 준 간단한 평가 (상세 근거가 없는 예시 업무용)
/// 예: 8.2점씩 → 총점 82
AiEvaluation _flatEvaluation(String id, double score, DateTime at, {int version = 1}) =>
    AiEvaluation(
      id: id,
      submissionVersion: version,
      criteriaVersion: 2,
      createdAt: at,
      items: [
        for (final item in demoCriteria().items)
          EvaluationItem(name: item.name, weight: item.weight, score: score),
      ],
    );

/// 예시 AI 평가 결과 {업무 id: [평가 …]}
///
/// 업무별 최신 점수: 나 80·82·84 (평균 82), 팀원 B 78·84 (평균 81), 팀원 C 70·74 (평균 72)
/// → 평가받은 업무 7개 팀 평균 79점 (피그마 18)
Map<String, List<AiEvaluation>> demoEvaluations() => {
      // 나
      't5': [_flatEvaluation('ev-t5', 8.0, DateTime(2026, 10, 4, 21))],
      't6': [_flatEvaluation('ev-t6', 8.2, DateTime(2026, 10, 7, 13))],
      't7': [_flatEvaluation('ev-t7', 8.4, DateTime(2026, 10, 13, 23))],
      // 팀원 B — t8은 피그마 15번 화면의 예시 (v1 64점 → v2 78점)
      't8': [
        _flatEvaluation('ev-t8-1', 6.4, DateTime(2026, 10, 19, 21, 40)),
        AiEvaluation(
          id: 'ev-t8-2',
          submissionVersion: 2,
          criteriaVersion: 2,
          createdAt: DateTime(2026, 10, 20, 22, 40),
          items: const [
            EvaluationItem(name: '문제 정의', weight: 25, score: 9,
                evidence: '본 보고서는 … 지역별 차이를 규명하는 것을 목적으로 한다', page: 1),
            EvaluationItem(name: '분석 과정', weight: 20, score: 8,
                evidence: '회귀분석을 선택한 이유는 …', page: 3),
            EvaluationItem(name: '결과 해석', weight: 15, score: 8,
                evidence: '그림 4에서 보듯 …', page: 6),
            EvaluationItem(name: '데이터 출처', weight: 15, score: 5,
                note: '표 2·3에 출처 표기 없음'),
            EvaluationItem(name: '한계점 서술', weight: 25, score: 8,
                evidence: '표본 수가 적다는 한계가 있다', page: 8, note: '1문장뿐이라 짧아요'),
          ],
          suggestions: [
            '표 2·3에 데이터 출처(기관명, 연도)를 적어주세요',
            '결론 앞에 분석 한계 1문단을 추가해 보세요',
          ],
        ),
      ],
      't10': [_flatEvaluation('ev-t10', 8.4, DateTime(2026, 10, 11, 19))],
      // 팀원 C
      't15': [_flatEvaluation('ev-t15', 7.0, DateTime(2026, 10, 9, 22))],
      't16': [_flatEvaluation('ev-t16', 7.4, DateTime(2026, 10, 19, 16))],
    };

/// 예시 피드백 댓글 {업무 id: [댓글 …]} — 12-2 과제물 화면
Map<String, List<FeedbackComment>> demoComments() => {
      't8': [
        FeedbackComment(id: 'cm1', authorId: 'c', submissionVersion: 2, isChangeRequest: true,
            text: '표 2의 단위가 빠져 있어요. 출처도 같이 적어주세요.',
            createdAt: DateTime(2026, 10, 20, 22, 10)),
        FeedbackComment(id: 'cm1-r1', authorId: 'b', submissionVersion: 2, parentId: 'cm1',
            text: '출처 추가해서 v3에 반영할게요!', createdAt: DateTime(2026, 10, 20, 22, 30)),
        FeedbackComment(id: 'cm2', authorId: 'me', submissionVersion: 2,
            text: '결론 부분 흐름 좋아요!', createdAt: DateTime(2026, 10, 20, 21, 50)),
        FeedbackComment(id: 'cm3', authorId: 'c', submissionVersion: 1, isChangeRequest: true,
            resolved: true, text: '그래프 축 이름 추가 부탁해요.',
            createdAt: DateTime(2026, 10, 19, 22, 0)),
      ],
    };

/// 예시 알림 (26 알림). 위 2개는 안 읽음.
List<AppNotification> demoNotifications() => [
      AppNotification(id: 'n1', type: NotificationType.deadline,
          title: '[설문 문항 정리] 오늘 마감이에요', body: '마감 · 오늘 09:00 · 당일 알림',
          link: '/tasks/t1', createdAt: DateTime(2026, 10, 21, 9)),
      AppNotification(id: 'n2', type: NotificationType.deadline,
          title: '[데이터 시각화 초안] 마감이 하루 남았어요', body: '마감 · 오늘 09:00 · D-1 알림',
          link: '/tasks/t2', createdAt: DateTime(2026, 10, 21, 9)),
      AppNotification(id: 'n3', type: NotificationType.feedback, read: true,
          title: '팀원 C가 수정 요청을 남겼어요', body: '피드백 · 보고서_v2.pdf · 10/20',
          link: '/tasks/t8/submission', createdAt: DateTime(2026, 10, 20, 22, 10)),
      AppNotification(id: 'n4', type: NotificationType.evaluation, read: true,
          title: 'AI 평가가 끝났어요 · 78점', body: 'AI · [보고서 초안 작성] · 10/20',
          link: '/tasks/t8/result', createdAt: DateTime(2026, 10, 20, 22, 40)),
      AppNotification(id: 'n5', type: NotificationType.overdue, read: true,
          title: '[데이터 전처리] 마감이 하루 지났어요', body: '마감 · 지연 알림 · 10/18',
          link: '/tasks/t16', createdAt: DateTime(2026, 10, 18, 9)),
      AppNotification(id: 'n6', type: NotificationType.criteria, read: true,
          title: '평가 기준이 v2로 바뀌었어요', body: '기준 · 팀원 C · 10/12',
          link: '/tasks/sample/criteria', createdAt: DateTime(2026, 10, 12, 14)),
    ];
