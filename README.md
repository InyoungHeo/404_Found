# TEAMA+

대학생 팀 프로젝트 일정 및 업무 관리 AI Agent

## GitHub 협업 규칙

### 1. 브랜치 규칙
- `main`에는 직접 커밋하지 않는다.
- `develop`에서 기능별 브랜치를 생성한다.
- 브랜치 이름은 `feature/기능명` 형식으로 작성한다.
- 개발 완료 후 Pull Request(PR)를 통해 `develop`에 병합한다.

### 2. 커밋 메시지 규칙
- `feat`: 새로운 기능 추가
- `fix`: 오류 수정
- `ui`: 화면 디자인 수정
- `docs`: 문서 작성 및 수정

예시: `feat: 업무 등록 기능 구현`

### 3. 코드 병합 규칙
- PR 생성 후 팀원 1명 이상에게 검토받는다.
- 앱 실행 및 기능 테스트 후 병합한다.
- 충돌이 발생하면 팀원과 함께 해결한다.

### 4. 작업 공유 규칙
- 각자 담당 기능을 정하고 작업한다.
- 작업 시작 전 최신 코드를 가져온다.
- 다른 팀원이 수정 중인 파일을 변경할 때는 먼저 공유한다.
- 오류나 일정 지연은 즉시 공유한다.

### 5. 보안 규칙
- API 키, 비밀번호, 개인정보를 GitHub에 올리지 않는다.
  - 예외: Firebase 앱 설정 파일(`android/app/google-services.json`, `lib/firebase_options.dart`)은 앱 안에 들어가는 공개용 값이라 올린다. 대신 Firebase 콘솔의 보안 규칙으로 데이터를 지킨다.
  - Gemini API 키처럼 진짜 비밀 키는 절대 올리지 않는다 (Cloud Functions의 Secret Manager 사용).

---

## 앱 실행하기

> 테스트 기기: **Medium Phone API 37** 에뮬레이터 (Pixel 7 에뮬레이터는 화면이 검게 나오는 문제가 있었음)

```
git checkout feature/setup   # 작업할 브랜치로 이동
git pull                     # 최신 코드 받기
flutter pub get              # 라이브러리 받기
flutter analyze              # 오류 검사 → "No issues found!"면 통과
flutter test                 # 계산 규칙 테스트
flutter run                  # 에뮬레이터에서 실행
```

- 패키지 이름: `com.team404found.teamaplus`
- 앱을 켜면 00 스플래시 → 01 로그인 순서로 나온다.
- 로그인 화면의 **로고를 길게 누르면** 공통 부품 견본(개발용) 화면이 나온다.
- Firebase 연결 전까지는 `lib/data/temp_store.dart`(임시 저장소)에 데이터를 잠깐 저장한다. 앱을 끄면 사라진다.
- 08 팀 홈부터는 `lib/data/team_store.dart`의 예시 데이터(업무 16개, 팀원 3명, 10월 일정)를 보여 준다. 날짜는 피그마와 같게 **10/21 (수)** 로 고정해 두었다 (`TeamStore.today`).
- 과제물 올리기는 아직 실제 파일을 고르지 않고 예시 PDF가 올라간 것처럼 처리한다. AI 평가도 예시 점수를 만든다. (Firebase 연결 후 file_picker + Storage, Cloud Function + Gemini로 교체)
- 25 마이페이지의 "선호 역할 수정"·내 일정 "수정"은 06·07 화면을 수정 모드(`?edit=1`)로 다시 연다. 알림(26)은 예시 알림 + 앱 안에서 승인·평가·기준 변경을 하면 새로 생긴다.
- AI 도우미(23)는 요청 글의 낱말(회의·역할·요약)을 보고 정해진 답을 만든다. AI 제안 승인(24)은 **팀장만** 할 수 있어서, 예시 팀(팀장 = 팀원 C)에서는 승인 버튼이 흐리다. 04에서 직접 만든 팀으로 들어가면 내가 팀장이라 승인해 볼 수 있다.

## 폴더 구조

```
lib/
  main.dart            앱 시작점
  app.dart             테마 + 화면 지도 연결
  theme/               색·글자·간격 (피그마 Design System과 1:1)
    app_colors.dart      색 16개
    app_text_styles.dart 글자 스타일 11개 (Noto Sans KR)
    app_spacing.dart     여백·모서리·그림자
    app_theme.dart       Flutter 기본 위젯용 테마
  widgets/             공통 부품 (widgets.dart 하나만 import 하면 됨)
  router/
    routes.dart          화면 주소 모음
    app_router.dart      화면 지도 (어떤 주소에 어떤 화면)
    main_shell.dart      하단 탭 틀
  models/              데이터 모델 (Firestore 구조 초안)
  data/                임시 저장소 (묶음 B에서 Firestore로 교체)
    temp_store.dart      시작·팀 참여(00~07)에서 입력한 값
    team_store.dart      팀 안 데이터(08~26): 팀원·업무·일정·과제물·AI 제안
    sample_team_data.dart 피그마 숫자와 맞춘 예시 데이터 (오늘 = 10/21)
  logic/               계산 규칙
    task_logic.dart      진행률, 마감 배지, 이번 주 달력, 담당자 추천
    evaluation_logic.dart 평가 점수 표시, 지난 버전 대비, 피드백 수, 예시 평가 만들기
    metrics_logic.dart   마감 준수율, 팀원별 AI 평균, 종합 점수 (평가지표 16~19)
    schedule_logic.dart  한 달 달력, 일정 겹침, 회의 시간 후보 찾기 (20~23)
  utils/               입력 확인 규칙, 날짜 표시
  screens/             화면 (기능별 폴더)
    common/              임시 빈 화면 틀 (PlaceholderScreen)
    start/ team/ task/ submission/ evaluation/ metrics/ schedule/ ai/ etc/
    dev/                 공통 부품 견본 (개발 확인용)
test/                  계산 규칙 테스트
```

## 코드 작성 규칙

1. **색·글자는 직접 쓰지 않는다.** `Color(0xFF...)`, `TextStyle(fontSize: ...)` 대신
   `AppColors.primary`, `AppTextStyles.body14`를 쓴다. 디자인이 바뀌면 theme 폴더만 고치면 된다.
2. **공통 부품을 먼저 찾아 쓴다.** 버튼은 `AppButton`, 카드는 `AppCard`, 제목 줄은 `AppTopBar` 등.
   `import '../../widgets/widgets.dart';` 한 줄이면 모두 쓸 수 있다. 각 파일 맨 위에 사용 예가 있다.
3. **화면 이동은 주소로 한다.** `context.push(Routes.taskDetail(id))`(위에 쌓기),
   `context.go(Routes.home)`(바꾸기), `context.pop()`(뒤로).
4. **화면 파일 맨 위 주석에 피그마 번호를 적는다.**
5. 코드에는 한국어 주석을 단다.

## 화면 번호 ↔ 파일

00~26 모든 화면을 만들었다 (기능은 Firebase 연결 전이라 예시 데이터로 동작). 피그마와 같은 번호의 화면 파일을 열어 고치면 된다.
피그마 화면 33개 중 상태 화면(03-1, 12-1, 12-2)은 같은 파일에서 처리하고, 예시 시안(10-A, 13-A)은 만들지 않는다.

| 번호 | 화면 | 파일 | 주소 |
|---|---|---|---|
| 00 | 스플래시 | `screens/start/splash_screen.dart` | `/` |
| 01 | 로그인 | `screens/start/login_screen.dart` | `/login` |
| 02 | 회원가입 | `screens/start/signup_screen.dart` | `/signup` |
| 03 | 팀 목록 홈 (03-1 포함) | `screens/team/team_list_screen.dart` | `/teams` |
| 04 | 팀 만들기 | `screens/team/team_create_screen.dart` | `/teams/new` |
| 05 | 초대 코드로 참여 | `screens/team/team_join_screen.dart` | `/teams/join` |
| 06 | 온보딩 · 선호 역할 | `screens/team/onboarding_roles_screen.dart` | `/onboarding/roles` |
| 06-1 | 팀 참여 · 이 팀에서 맡을 역할 | `screens/team/onboarding_roles_screen.dart` (teamId 있을 때) | `/teams/:id/roles` |
| 07 | 온보딩 · 내 일정 | `screens/team/onboarding_schedule_screen.dart` | `/onboarding/schedule` |
| 08 | 팀 홈 (탭) | `screens/team/team_home_screen.dart` | `/home` |
| 09 | 업무 (탭) | `screens/task/task_list_screen.dart` | `/tasks` |
| 10 | 새 업무 · 수정 | `screens/task/task_form_screen.dart` | `/tasks/new`, `/tasks/:id/edit` |
| 11 | 업무 상세 | `screens/task/task_detail_screen.dart` | `/tasks/:id` |
| 12 | 과제물 (12-1, 12-2 포함) | `screens/submission/submission_screen.dart` | `/tasks/:id/submission` |
| 13 | 평가 기준 설정 | `screens/evaluation/criteria_screen.dart` | `/tasks/:id/criteria` |
| 14 | AI 평가 중 | `screens/evaluation/evaluation_progress_screen.dart` | `/tasks/:id/evaluate` |
| 15 | AI 평가 결과 | `screens/evaluation/evaluation_result_screen.dart` | `/tasks/:id/result` |
| 16 | 나의 평가 지표 (탭) | `screens/metrics/my_metrics_screen.dart` | `/metrics` |
| 17 | 팀원별 마감 준수율 | `screens/metrics/deadline_rate_screen.dart` | `/metrics/deadline` |
| 18 | 팀원별 AI 평가 점수 | `screens/metrics/ai_score_screen.dart` | `/metrics/ai-scores` |
| 19 | 팀원별 종합 점수 | `screens/metrics/overall_score_screen.dart` | `/metrics/overall` |
| 20 | 일정 (탭) | `screens/schedule/calendar_screen.dart` | `/schedule` |
| 21 | 일정 상세 | `screens/schedule/event_detail_screen.dart` | `/schedule/:id` |
| 22 | 일정 추가 · 수정 | `screens/schedule/event_form_screen.dart` | `/schedule/new`, `/schedule/:id/edit` |
| 23 | AI 도우미 (탭) | `screens/ai/ai_assistant_screen.dart` | `/ai` |
| 24 | AI 제안 승인 | `screens/ai/ai_suggestion_screen.dart` | `/ai/suggestion` |
| 25 | 마이페이지 | `screens/etc/profile_screen.dart` | `/profile` |
| 25-1 | 팀원 선호 역할 | `screens/etc/member_roles_screen.dart` | `/profile/members` |
| 26 | 알림 | `screens/etc/notifications_screen.dart` | `/notifications` |
