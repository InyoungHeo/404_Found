# TEAMA+ (팀에이쁠)

대학생 팀 프로젝트를 위한 일정·업무 관리 AI Agent 앱입니다.
데이터사이언스학과 캡스톤디자인 8조 404_FOUND

## 주요 기능

1. **개인/팀 일정**: 팀원들의 시간표, 시험기간과 팀 일정을 달력 하나에서 보고, 모두 비어 있는 회의 시간을 찾습니다.
2. **역할 분배**: 선호 역할과 지금까지 맡은 업무량(난이도 합)을 보고 담당자를 추천합니다. 한 사람에게 업무가 몰리면 경고합니다.
3. **업무 관리**: 업무를 만들고 담당자와 마감일을 정하고 완료 처리합니다. 바뀐 내용은 팀원 화면에 바로 반영됩니다.
4. **평가지표**: 진행률, 마감 준수율, AI 완성도 점수, 종합 점수를 계산해서 그래프로 보여 줍니다.
5. **알림**: 마감 3일 전, 하루 전, 당일, 지연 단계로 완료할 때까지 알려 줍니다. 앱 알림함과 휴대폰 푸시로 받습니다.

이 밖에 과제물 PDF 올리기와 AI 평가, 팀 게시판(이슈, 공지), AI 도우미, 팀 나가기와 팀 삭제 기능이 있습니다.

## 기술 스택

- Flutter 3.47.6, Dart 3.13 (안드로이드), 패키지 이름 `com.team404found.teamaplus`
- Firebase 프로젝트 `teama-9c9cf`
  - Authentication: Google 로그인
  - Cloud Firestore (서울 리전): 팀, 업무, 일정, 평가, 게시판 데이터
  - Storage: 과제물 PDF
  - Firebase AI Logic: Gemini 호출. API 키는 앱 코드에 넣지 않고 Firebase가 관리합니다.
  - Cloud Functions: 마감 알림 발송, 업무나 팀을 지웠을 때 남은 데이터 정리
  - Cloud Messaging(FCM): 휴대폰 푸시 알림
- 디자인: Figma. 피그마의 화면 번호(00~27)를 코드에서도 그대로 씁니다.

---

## GitHub 협업 규칙

### 1. 브랜치
- `main`에는 직접 커밋하지 않습니다.
- `develop`에서 새 브랜치를 만들어 작업합니다. 기능은 `feature/기능명`, 수정은 `fix/내용`으로 이름을 붙입니다.
- 작업이 끝나면 Pull Request로 `develop`에 합칩니다. PR을 만들 때 base가 `develop`인지 꼭 확인합니다.

### 2. 커밋 메시지
- `feat`: 새 기능
- `fix`: 오류 수정
- `ui`: 화면 디자인 수정
- `docs`: 문서 수정

예시: `feat: 업무 등록 기능 추가`

### 3. 병합
- PR은 팀원 1명 이상이 확인한 뒤 합칩니다.
- `flutter analyze`에서 오류가 없고, 앱에서 기능이 동작하는 것을 확인한 다음 합칩니다.
- 충돌이 나면 관련 팀원과 같이 해결합니다.

### 4. 작업 공유
- 각자 맡은 기능을 정하고 작업합니다.
- 작업을 시작하기 전에 `develop` 최신 코드를 받습니다.
- 다른 팀원이 고치고 있는 파일을 바꿔야 하면 먼저 이야기합니다.
- `dart format lib`, `dart fix --apply`는 폴더 전체에 돌리지 않습니다. 다른 사람 파일까지 한꺼번에 바뀌어 충돌이 커집니다.
- 오류나 일정 지연은 바로 공유합니다.

### 5. 보안
- API 키, 비밀번호, 개인정보는 GitHub에 올리지 않습니다.
  - `android/app/google-services.json`, `lib/firebase_options.dart`는 앱에 들어가는 공개용 설정 값이라 저장소에 포함합니다. 데이터는 Firebase 보안 규칙으로 보호합니다.
- 보안 규칙은 Firebase 콘솔에 적용되어 있고, 같은 내용을 `firestore.rules`, `storage.rules`에 사본으로 둡니다. 규칙을 바꾸면 콘솔과 두 파일을 함께 고치고 PR 설명에 적습니다.

---

## 실행 방법

테스트 기기: Android 에뮬레이터 Medium Phone API 37

```
git switch develop
git pull
flutter pub get
flutter analyze
flutter test
flutter run
```

| 명령 | 하는 일 |
|---|---|
| `git switch develop`, `git pull` | 최신 코드 받기 |
| `flutter pub get` | 패키지 설치 |
| `flutter analyze` | 코드 검사 (`No issues found!`가 나오면 통과) |
| `flutter test` | 계산 규칙 자동 테스트 |
| `flutter run` | 에뮬레이터에서 앱 실행 |

- 앱을 켜면 스플래시(00) 다음에 로그인(01) 화면이 나옵니다. 로그인은 Google 계정만 지원합니다.
- 처음 로그인하면 프로필(02), 선호 역할(06), 내 일정(07)을 입력한 뒤 팀 목록(03)으로 갑니다.
- 로그인 화면의 로고를 길게 누르면 개발용 공통 부품 견본 화면이 열립니다.
- `lib/data/sample_team_data.dart`의 `useSampleData`를 `true`로 바꾸면 예시 데이터로 화면을 볼 수 있습니다. 기본값은 `false`(실제 Firestore 데이터)입니다.

### Cloud Functions 배포

`functions` 폴더를 고쳤을 때만 합니다.

```
cd functions
npm install
cd ..
firebase deploy --only functions
```

`npm install`은 처음 한 번만 하면 됩니다.

---

## 화면 번호

| 번호 | 화면 | 번호 | 화면 |
|---|---|---|---|
| 00 / 01 / 02 | 스플래시 / 로그인 / 프로필 설정 | 16 ~ 19 | 나의 평가 지표 / 팀원별 마감 준수율, AI 점수, 종합 점수 |
| 03 / 04 / 05 | 팀 목록 / 팀 만들기 / 초대 코드로 참여 | 20 / 21 / 22 | 일정 달력 / 일정 상세 / 일정 추가, 수정 |
| 06 / 06-1 / 07 | 선호 역할 / 이 팀에서 맡을 역할 / 내 일정 | 23 / 24 | AI 도우미 / AI 제안 승인 |
| 08 / 09 / 10 / 11 | 팀 홈 / 업무 목록 / 새 업무, 수정 / 업무 상세 | 25 / 25-1 / 26 | 마이페이지 / 팀원 선호 역할 / 알림 |
| 12 (12-1 ~ 12-7) | 과제물 (올리기, 메뉴, 삭제, 댓글) | 27 / 27-1 / 27-2 | 팀 게시판 / 글쓰기 / 글 상세 |
| 13 / 14 / 15 / 15-1 | 평가 기준(사용 안 함) / AI 평가 중 / 결과 / 상세보기 | | |

하단 탭: 홈(08), 업무(09), AI(23), 일정(20), 지표(16)

---

## 폴더와 파일

### 앱 시작

| 파일 | 내용 |
|---|---|
| `lib/main.dart` | 앱 시작점. Firebase 연결, 팀 목록 구독, 푸시 알림 준비를 한 뒤 앱을 띄웁니다. |
| `lib/app.dart` | 테마(색, 글꼴)와 화면 이동(라우터)을 연결합니다. |
| `lib/firebase_options.dart` | Firebase 연결 설정 (자동 생성 파일) |

### theme/ — 색, 글자, 간격

피그마 Design System과 같은 값을 씁니다. 화면 파일에는 색이나 글자 크기를 직접 쓰지 않고 여기 값을 가져다 씁니다.

| 파일 | 내용 |
|---|---|
| `app_colors.dart` | 색 (남색 팔레트, 글자색, 테두리, 경고색, 팀원별 점 색) |
| `app_text_styles.dart` | 글자 크기와 굵기 (Noto Sans KR) |
| `app_spacing.dart` | 여백, 모서리 둥글기, 그림자 |
| `app_theme.dart` | 버튼, 입력칸 같은 기본 위젯에 적용하는 테마 |

### router/ — 화면 이동

| 파일 | 내용 |
|---|---|
| `routes.dart` | 화면 주소 목록 (예: `/tasks/{id}`는 11 업무 상세) |
| `app_router.dart` | 주소마다 어떤 화면을 여는지 정합니다. |
| `main_shell.dart` | 하단 탭 5개 |

### models/ — 데이터 모델

Firestore 문서와 같은 필드 이름을 쓰고, `fromMap`/`toMap`으로 읽고 저장합니다.

| 파일 | 내용 |
|---|---|
| `models.dart` | 모델 파일을 한 번에 가져오는 묶음 |
| `app_user.dart` | 사용자 (이름, 이메일, 선호 역할, 알림 설정) |
| `team.dart` | 팀(이름, 과목, 팀장, 초대 코드, 최종 마감)과 팀원(역할, 시간표) |
| `task.dart` | 업무 (담당자, 마감, 상태, 난이도, 필요 역할, 과제 유형) |
| `event.dart` | 일정 (팀 일정, 개인 일정, 반복, 공개 여부) |
| `submission.dart` | 과제물 버전, 피드백 댓글 |
| `evaluation.dart` | AI 평가 결과 (항목별 점수, 근거, 개선사항) |
| `post.dart` | 팀 게시판 글과 댓글 (이슈, 공지, 이슈 상태) |
| `app_notification.dart` | 알림 (종류, 제목, 연결된 팀과 업무) |
| `ai_suggestion.dart` | AI 제안 (24번 화면, 앱 메모리에만 보관) |
| `model_utils.dart` | Firestore 값을 날짜나 목록으로 바꾸는 함수 |

### services/ — Firebase 연결

화면에서 직접 부르지 않고 `data/team_store.dart`를 거쳐 사용합니다.

| 파일 | 내용 |
|---|---|
| `auth_service.dart` | Google 로그인과 로그아웃, 내 프로필과 설정 저장 |
| `team_service.dart` | 팀 목록 실시간 구독, 팀 만들기, 참여, 나가기, 삭제 |
| `task_service.dart` | 업무 실시간 구독, 추가, 수정, 삭제 |
| `event_service.dart` | 일정 실시간 구독, 추가, 수정, 삭제 |
| `schedule_service.dart` | 07 내 시간표와 시험기간 저장 |
| `submission_service.dart` | 과제물 PDF를 Storage에 올리기, 내려받기, 버전 삭제 |
| `evaluation_service.dart` | AI 평가 결과 저장, 구독, 삭제 |
| `comment_service.dart` | 과제물 피드백 댓글 저장, 구독, 삭제 |
| `post_service.dart` | 팀 게시판 글과 댓글, 이슈 상태 변경 |
| `notification_service.dart` | 푸시 토큰 저장, 알림함 구독, 변경 알림 저장, 푸시를 누르면 해당 업무 열기 |
| `gemini_service.dart` | Gemini 호출: 과제물 AI 평가, 업무의 필요 역할과 난이도 판단, AI 도우미 |

### data/ — 앱 안 데이터 저장소

화면은 이 파일들에서만 데이터를 읽고 씁니다.

| 파일 | 내용 |
|---|---|
| `temp_store.dart` | 로그인한 사용자 정보, 내 팀 목록, 설정 |
| `team_store.dart` | 지금 열린 팀의 팀원, 업무, 일정, 과제물, 평가, 게시판, 알림과 저장 함수 |
| `sample_team_data.dart` | 예시 데이터와 `useSampleData` 설정 |

### logic/ — 계산 규칙

점수와 비율은 모두 여기서 계산하고, `test/`에서 자동으로 검사합니다.

| 파일 | 내용 |
|---|---|
| `task_logic.dart` | 진행률, 마감 표시(D-1, 지연), 그날 일정, 담당자 추천(역할 일치 후 업무량 균형) |
| `metrics_logic.dart` | 마감 준수율, AI 평균 점수, 종합 점수 |
| `evaluation_logic.dart` | AI 평가 총점 계산, 근거 확인 필요 표시 |
| `schedule_logic.dart` | 달력, 일정 겹침 확인, 회의 시간 찾기, 시간표를 일정으로 바꾸기 |

### utils/ — 공통 함수

| 파일 | 내용 |
|---|---|
| `date_utils.dart` | 날짜 표시 (예: 10/22 (목), 오늘, D-day) |
| `validators.dart` | 입력값 확인 (이름, 초대 코드 등) |
| `error_message.dart` | 오류를 원인에 맞는 안내 문장으로 바꿉니다 (`friendlyError`). |

### widgets/ — 공통 부품

화면에서는 `widgets.dart` 하나만 import 합니다.

| 파일 | 내용 |
|---|---|
| `widgets.dart` | 공통 부품 묶음 |
| `app_button.dart` | 버튼 (남색, 연한 색, 테두리, 위험 / 크기별) |
| `app_card.dart` | 흰색 카드 |
| `app_badge.dart` | 작은 배지 (D-1, 팀장, 이슈 등) |
| `app_chip.dart` | 선택 칩 (역할, 난이도) |
| `app_input.dart` | 입력칸 |
| `app_checkbox.dart` | 체크박스 |
| `app_toggle.dart` | 켜고 끄는 스위치 |
| `app_tab_bar.dart` | 하단 탭 막대 |
| `app_top_bar.dart` | 상단 제목 줄 (뒤로가기, 오른쪽 버튼) |
| `app_avatar.dart` | 이름 첫 글자가 들어간 동그라미 |
| `app_notice.dart` | 안내 상자 |
| `ai_mark.dart` | AI 표시 아이콘 |
| `ai_suggestion_card.dart` | 08 팀 홈의 AI 제안 카드 |
| `link_row.dart` | 아이콘, 제목, 화살표가 있는 한 줄 (다른 화면으로 이동) |
| `task_row.dart` | 업무 한 줄 (완료 체크, 제목, 마감 배지) |
| `weekly_schedule_grid.dart` | 07, 25 화면의 주간 시간표 |

### screens/ — 화면

각 파일 맨 위 주석에 피그마 화면 번호를 적어 두었습니다.

| 파일 | 화면 |
|---|---|
| `start/splash_screen.dart` | 00 스플래시 |
| `start/login_screen.dart` | 01 로그인 |
| `start/signup_screen.dart` | 02 프로필 설정 (첫 로그인) |
| `start/auth_widgets.dart` | 00~02 공통 부품 |
| `team/team_list_screen.dart` | 03 팀 목록 |
| `team/team_create_screen.dart` | 04 팀 만들기 |
| `team/team_join_screen.dart` | 05 초대 코드로 참여 |
| `team/onboarding_roles_screen.dart` | 06 선호 역할, 06-1 이 팀에서 맡을 역할 (25에서 열면 수정 화면) |
| `team/onboarding_schedule_screen.dart` | 07 내 일정 (시간표, 시험기간 / 25에서 열면 수정 화면) |
| `team/onboarding_widgets.dart` | 06, 07 상단 진행 막대와 제목 |
| `team/team_home_screen.dart` | 08 팀 홈 (진행률, 이번 주 일정, 내 담당 업무, 팀 게시판) |
| `task/task_list_screen.dart` | 09 업무 목록 (완료 체크는 담당자만 가능) |
| `task/task_form_screen.dart` | 10 새 업무, 수정 (과제 유형 선택, AI 담당자 추천) |
| `task/task_detail_screen.dart` | 11 업무 상세 |
| `submission/submission_screen.dart` | 12 과제물 (올리기, 버전, 내려받기, 삭제, 피드백 댓글) |
| `evaluation/criteria_screen.dart` | 13 평가 기준 설정 (현재 사용 안 함) |
| `evaluation/evaluation_progress_screen.dart` | 14 AI 평가 중 |
| `evaluation/evaluation_result_screen.dart` | 15 AI 평가 결과, 15-1 상세보기 |
| `metrics/my_metrics_screen.dart` | 16 나의 평가 지표 |
| `metrics/deadline_rate_screen.dart` | 17 팀원별 마감 준수율 |
| `metrics/ai_score_screen.dart` | 18 팀원별 AI 평가 점수 |
| `metrics/overall_score_screen.dart` | 19 팀원별 종합 점수 |
| `metrics/metrics_widgets.dart` | 16~19 공통 카드, 막대, 범례 |
| `schedule/calendar_screen.dart` | 20 일정 달력 |
| `schedule/event_detail_screen.dart` | 21 일정 상세 |
| `schedule/event_form_screen.dart` | 22 일정 추가, 수정 (일정 겹침 안내) |
| `ai/ai_assistant_screen.dart` | 23 AI 도우미 (회의 시간 찾기, 업무량 확인, 진행 요약, 담당자 추천) |
| `ai/ai_suggestion_screen.dart` | 24 AI 제안 승인 |
| `etc/profile_screen.dart` | 25 마이페이지 (내 정보, 선호 역할, 내 일정, 알림 설정, 팀 나가기, 팀 삭제, 로그아웃) |
| `etc/member_roles_screen.dart` | 25-1 팀원 선호 역할 |
| `etc/notifications_screen.dart` | 26 알림 (누르면 해당 업무 상세로 이동) |
| `board/board_screen.dart` | 27 팀 게시판 |
| `board/post_form_sheet.dart` | 27-1 글쓰기 |
| `board/post_detail_screen.dart` | 27-2 글 상세 (이슈 상태, 댓글, 다른 담당자 추천) |
| `board/board_widgets.dart` | 게시판 공통 부품 |
| `common/placeholder_screen.dart` | 아직 만들지 않은 화면 자리 |
| `dev/component_gallery_screen.dart` | 공통 부품 견본 (개발용) |

### functions/ — 서버 (Cloud Functions, Node 22, 서울 리전)

| 함수 (`functions/index.js`) | 내용 |
|---|---|
| `sendDeadlineReminders` | 매일 오전 9시에 마감이 가까운 업무와 지연된 업무를 찾아 알림함에 저장하고 푸시를 보냅니다. |
| `cleanupDeletedTask` | 업무를 지우면 그 업무의 댓글, 과제물, 평가, PDF를 함께 지웁니다. |
| `cleanupDeletedTeam` | 팀을 지우면 팀 아래 데이터와 PDF를 모두 지웁니다. |

### test/ — 자동 테스트

`flutter test`로 실행합니다.

| 파일 | 내용 |
|---|---|
| `task_logic_test.dart` | 진행률, 마감 표시, 담당자 추천 |
| `metrics_logic_test.dart` | 마감 준수율, AI 평균, 종합 점수 |
| `evaluation_logic_test.dart` | AI 평가 총점, 근거 확인 |
| `schedule_logic_test.dart` | 달력, 일정 겹침, 회의 시간 찾기 |
| `task_model_test.dart` | 업무 저장과 불러오기 (과제 유형 포함) |
| `utils_test.dart` | 날짜 표시, 입력값 확인 |
| `widget_test.dart` | 디자인 색 값, 기한 내 완료와 지연 판정, 업무 저장과 불러오기, 개인 일정 비공개 |

### 그 밖의 파일

| 파일 | 내용 |
|---|---|
| `pubspec.yaml` | 앱 이름, 버전, 사용하는 패키지 |
| `analysis_options.yaml` | `flutter analyze` 검사 규칙 |
| `firebase.json`, `.firebaserc` | Firebase 프로젝트와 Functions 배포 설정 |
| `firestore.rules` | Firestore 보안 규칙 사본. 업무와 일정은 팀원만 읽고 쓸 수 있고, 업무 완료는 담당자만, 댓글과 글 삭제는 작성자만 할 수 있습니다. (콘솔 적용본과 같은 내용, 배포에는 사용하지 않음) |
| `storage.rules` | Storage 보안 규칙 사본. 팀원만 읽을 수 있고, 14MB 이하 PDF만 올릴 수 있으며, 삭제는 올린 사람만 할 수 있습니다. |
| `android/app/google-services.json` | 안드로이드 Firebase 연결 설정 |
| `android/app/src/main/AndroidManifest.xml` | 앱 권한과 설정. 푸시 알림 기본 채널을 "마감 알림"으로 지정합니다. |
| `android/app/src/main/kotlin/.../MainActivity.kt` | 앱이 켜질 때 "마감 알림" 채널(중요도 높음)을 만듭니다. 앱 밖에 있을 때 푸시가 화면 위 팝업으로 뜹니다. |
