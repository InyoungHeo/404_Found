/// 화면 주소 모음.
///
/// 화면을 옮길 때 주소 글자를 직접 쓰지 말고 여기 값을 쓴다.
/// 예: `context.push(Routes.taskDetail(task.id))`, `context.go(Routes.home)`
///
/// 괄호 안 숫자는 피그마 화면 번호다.
class Routes {
  Routes._();

  // ── 1. 시작하기 · 팀 참여 ──
  static const splash = '/'; // 00 스플래시
  static const login = '/login'; // 01 로그인
  static const signup = '/signup'; // 02 회원가입
  static const teams = '/teams'; // 03 팀 목록 홈 (03-1: 팀이 있을 때 상태)
  static const teamCreate = '/teams/new'; // 04 팀 만들기
  static const teamJoin = '/teams/join'; // 05 초대 코드로 참여
  static String teamJoinWithCode(String code) => '/teams/join?code=$code'; // 05 (코드 포함)
  static const onboardingRoles = '/onboarding/roles'; // 06 온보딩 · 선호 역할
  static String teamRoles(String teamId) => '/teams/$teamId/roles'; // 06-1 이 팀에서 맡을 역할
  static const onboardingSchedule = '/onboarding/schedule'; // 07 온보딩 · 내 일정
  static const onboardingScheduleThenHome = '/onboarding/schedule?next=home'; // 07 (끝나면 팀 홈)
  static const editRoles = '/onboarding/roles?edit=1'; // 06 수정 모드 (25 "선호 역할 수정")
  static const editSchedule = '/onboarding/schedule?edit=1'; // 07 수정 모드 (25 내 일정 "수정")

  // ── 하단 탭 5개 ──
  static const home = '/home'; // 08 팀 홈 (탭: 홈)
  static const tasks = '/tasks'; // 09 업무 목록 (탭: 업무)
  static const ai = '/ai'; // 23 AI 도우미 (탭: AI)
  static const schedule = '/schedule'; // 20 일정 (탭: 일정)
  static const metrics = '/metrics'; // 16 나의 평가 지표 (탭: 지표)

  /// 20 일정 탭을 그 날짜가 선택된 채로 연다 (예: AI가 잡은 회의 날짜)
  static String scheduleOn(DateTime date) => '/schedule?date=${_ymd(date)}';

  /// 23 AI 도우미 탭을 열면서 바로 물어본다. ask: 'meeting'(회의 잡기)
  static String aiAsk(String ask) => '/ai?ask=$ask';

  // ── 2. 업무 · 과제 평가 ──
  static const taskNew = '/tasks/new'; // 10 새 업무
  static String taskNewWith(String title) => // 10 새 업무 (업무명 미리 넣기)
      '/tasks/new?title=${Uri.encodeQueryComponent(title)}';
  static String taskDetail(String taskId) => '/tasks/$taskId'; // 11 업무 상세
  static String taskEdit(String taskId) => '/tasks/$taskId/edit'; // 10 업무 수정
  static String submission(String taskId) => '/tasks/$taskId/submission'; // 12 과제물
  static String criteria(String taskId) => '/tasks/$taskId/criteria'; // 13 평가 기준
  // 14 AI 평가 중. version = 평가할 과제물 버전 (없으면 최신)
  static String evaluate(String taskId, {int? version}) =>
      version == null ? '/tasks/$taskId/evaluate' : '/tasks/$taskId/evaluate?v=$version';
  // 15 AI 평가 결과. version을 주면 그 과제물 버전의 평가를, 없으면 최신 평가를 보여 준다.
  static String evaluationResult(String taskId, {int? version}) =>
      version == null ? '/tasks/$taskId/result' : '/tasks/$taskId/result?v=$version';
  // 15-1 AI 평가 상세보기 (주요 개선사항: 수정할 부분 · 문제점 · 개선 방향)
  static String evaluationDetail(String taskId, {int? version}) =>
      version == null ? '/tasks/$taskId/result-detail' : '/tasks/$taskId/result-detail?v=$version';

  // ── 팀 게시판 ──
  static const board = '/home/board'; // 27 팀 게시판 (홈 탭 안, 하단 탭 보임)
  static String postDetail(String postId) => '/posts/$postId'; // 27-2 글 상세 (하단 탭 없음)

  // ── 3. 평가지표 (지표 탭 안) ──
  static const deadlineRate = '/metrics/deadline'; // 17 팀원별 마감 준수율
  static const aiScores = '/metrics/ai-scores'; // 18 팀원별 AI 평가 점수
  static const overallScore = '/metrics/overall'; // 19 팀원별 종합 점수

  // ── 4. 일정 · AI ──
  static const eventNew = '/schedule/new'; // 22 일정 추가
  static String eventNewOn(DateTime date) => '/schedule/new?date=${_ymd(date)}'; // 22 (그 날짜로)
  static String eventDetail(String eventId) => '/schedule/$eventId'; // 21 일정 상세
  static String eventEdit(String eventId) => '/schedule/$eventId/edit'; // 22 일정 수정
  static const aiSuggestion = '/ai/suggestion'; // 24 AI 제안 승인

  // ── 5. 기타 ──
  static const profile = '/profile'; // 25 마이페이지
  static const memberRoles = '/profile/members'; // 25-1 팀원 선호 역할
  static const notifications = '/notifications'; // 26 알림

  // ── 개발 확인용 ──
  static const gallery = '/dev/gallery'; // 공통 부품 견본

  /// 실제 데이터가 붙기 전, 빈 화면끼리 이동할 때 쓰는 예시 id
  static const sampleId = 'sample';

  /// 2026-10-21 모양 (주소에 날짜를 넣을 때)
  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
