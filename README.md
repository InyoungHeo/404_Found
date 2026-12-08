# TEAMA+ (팀에이쁠)

대학생 팀 프로젝트 일정 및 업무 관리 AI Agent — 데이터사이언스학과 캡스톤 8조 404_FOUND

## 주요 기능

1. **개인/팀 일정**: 팀원 개인 일정(시간표·시험기간)과 팀 일정을 한 달력에, 모두 비는 회의 시간 찾기
2. **역할 분배**: 선호 역할과 업무량(난이도 합)을 보고 담당자 추천, 한 사람에게 몰리면 경고
3. **업무 관리**: 업무 만들기·담당자·마감·완료 처리, Firestore 실시간 반영
4. **평가지표**: 진행률, 마감 준수율, AI 완성도 점수, 종합 점수 계산·시각화
5. **알림**: 마감 D-3 · D-1 · 당일 · 지연 단계별 리마인드 (앱 알림함 + 휴대폰 푸시)

그 밖에 과제물 PDF 올리기·AI 평가, 팀 게시판(이슈·공지), AI 도우미(일정·업무 질문), 팀 나가기·삭제

## 기술 스택

- Flutter 3.47.6 / Dart 3.13 (안드로이드), 패키지 이름 `com.team404found.teamaplus`
- Firebase 프로젝트 `teama-9c9cf`
  - Authentication: Google 로그인
  - Cloud Firestore (서울): 팀·업무·일정·평가·게시판 데이터
  - Storage: 과제물 PDF
  - Firebase AI Logic: Gemini 호출 (API 키는 앱 코드에 없음, Firebase가 서버에서 관리)
  - Cloud Functions: 마감 알림, 업무·팀 삭제 정리
  - Cloud Messaging(FCM): 휴대폰 푸시
- 디자인: Figma (화면 번호 00~27 = 코드 화면 번호)

---

## GitHub 협업 규칙

### 1. 브랜치 규칙
- `main`에는 직접 커밋하지 않는다.
- `develop`에서 기능별 브랜치를 만든다. (`feature/기능명`, 고칠 때는 `fix/내용`)
- 개발이 끝나면 Pull Request(PR)로 `develop`에 합친다. **PR의 base가 `develop`인지 꼭 확인한다.**

### 2. 커밋 메시지 규칙
- `feat`: 새로운 기능 추가
- `fix`: 오류 수정
- `ui`: 화면 디자인 수정
- `docs`: 문서 작성 및 수정

예시: `feat: 업무 등록 기능 추가`

### 3. 코드 병합 규칙
- PR을 만들고 팀원 1명 이상에게 검토받는다.
- `flutter analyze` 오류 0, 앱 실행·기능 확인 후 합친다.
- 충돌이 나면 팀원과 함께 해결한다.

### 4. 작업 공유 규칙
- 각자 담당 기능을 정하고 작업한다.
- 작업 시작 전 `develop` 최신 코드를 받는다.
- 다른 팀원이 고치고 있는 파일을 바꿀 때는 먼저 말한다.
- `dart format lib`·`dart fix --apply`를 폴더 전체에 돌리지 않는다 (다른 사람 파일이 수십 개 바뀜).
- 오류나 일정 지연은 바로 공유한다.

### 5. 보안 규칙
- API 키, 비밀번호, 개인정보를 GitHub에 올리지 않는다.
  - 예외: Firebase 앱 설정 파일(`android/app/google-services.json`, `lib/firebase_options.dart`)은 앱 안에 들어가는 공개용 값이라 올린다. 데이터는 Firebase 콘솔의 보안 규칙으로 지킨다.
- Firestore·Storage 보안 규칙은 Firebase 콘솔에 적용되어 있고, 같은 내용을 `firestore.rules`·`storage.rules`에 사본으로 둔다. 규칙을 바꾸면 콘솔과 두 파일을 같이 고치고 PR 설명에 적는다.

---

## 앱 실행하기

> 테스트 기기: **Medium Phone API 37** 에뮬레이터

```
git switch develop           # 최신 코드가 있는 브랜치로 이동
git pull                     # 최신 코드 받기
flutter pub get              # 라이브러리 받기
flutter analyze              # 오류 검사 → "No issues found!"면 통과
flutter test                 # 계산 규칙 테스트
flutter run                  # 에뮬레이터에서 실행
```

- 앱을 켜면 00 스플래시 → 01 로그인(Google) 순서로 나온다. 이메일 로그인은 화면만 있고 "Google 로그인만 지원" 안내가 뜬다.
- 첫 로그인이면 02 프로필 → 06 선호 역할 → 07 내 일정 → 03 팀 목록으로 간다.
- 로그인 화면의 **로고를 길게 누르면** 공통 부품 견본(개발용) 화면이 나온다.
- 예시 데이터 스위치: `lib/data/sample_team_data.dart`의 `useSampleData` (기본 `false` = 실제 Firestore 데이터)

### Cloud Functions 배포 (functions 폴더를 고쳤을 때만)

```
cd functions
npm install                  # 처음 한 번
cd ..
firebase deploy --only functions
```

---

## 화면 번호 (피그마 = 코드)

| 번호 | 화면 | 번호 | 화면 |
|---|---|---|---|
| 00 / 01 / 02 | 스플래시 / 로그인 / 프로필 설정 | 16~19 | 나의 평가 지표 / 팀원별 마감 준수율 · AI 점수 · 종합 점수 |
| 03 / 04 / 05 | 팀 목록 / 팀 만들기 / 초대 코드 참여 | 20 / 21 / 22 | 일정 달력 / 일정 상세 / 일정 추가·수정 |
| 06 / 06-1 / 07 | 선호 역할 / 이 팀에서 맡을 역할 / 내 일정 | 23 / 24 | AI 도우미 / AI 제안 승인 |
| 08 / 09 / 10 / 11 | 팀 홈 / 업무 목록 / 새 업무·수정 / 업무 상세 | 25 / 25-1 / 26 | 마이페이지(팀 나가기·삭제) / 팀원 선호 역할 / 알림 |
| 12 (12-1~12-7) | 과제물 (올리기·메뉴·삭제·댓글) | 27 / 27-1 / 27-2 | 팀 게시판 / 글쓰기 / 글 상세 |
| 13 / 14 / 15 / 15-1 | 평가 기준(안 씀) / AI 평가 중 / 결과 / 상세보기 | | |

하단 탭 5개: 홈(08) · 업무(09) · AI(23) · 일정(20) · 지표(16)

---

## 파일 설명

### 앱 시작

| 파일 | 내용 |
|---|---|
| `lib/main.dart` | 앱 시작점. Firebase를 켜고, 팀 목록 구독·알림(FCM)을 시작한 뒤 앱을 띄운다 |
| `lib/app.dart` | 앱의 뿌리 위젯. 테마(색·글꼴)와 화면 지도(라우터)를 연결한다 |
| `lib/firebase_options.dart` | Firebase 연결 설정 (자동 생성, 공개용 값) |

### theme/ — 색·글자·간격 (피그마 Design System과 1:1, 화면에 색을 직접 쓰지 않음)

| 파일 | 내용 |
|---|---|
| `app_colors.dart` | 남색 팔레트 등 색 모음 (글자색·테두리·경고색·팀원 점 색) |
| `app_text_styles.dart` | 글자 크기·굵기 모음 (Noto Sans KR) |
| `app_spacing.dart` | 여백·모서리 둥글기·그림자 |
| `app_theme.dart` | Flutter 기본 위젯(버튼·입력칸 등)에 적용하는 테마 |

### router/ — 화면 이동

| 파일 | 내용 |
|---|---|
| `routes.dart` | 화면 주소 모음 (예: `/tasks/{id}` = 11 업무 상세) |
| `app_router.dart` | 화면 지도: 어떤 주소에서 어떤 화면을 여는지 |
| `main_shell.dart` | 하단 탭 5개 틀 |

### models/ — 데이터 모양 (Firestore 문서와 같은 이름, `fromMap`/`toMap`)

| 파일 | 내용 |
|---|---|
| `models.dart` | 모델 전체를 한 번에 가져오는 묶음 파일 |
| `app_user.dart` | 사용자 (이름·이메일·기본 선호 역할·마감 리마인드 설정) |
| `team.dart` | 팀(이름·과목·팀장·초대 코드·최종 마감)과 팀원(역할·시간표) |
| `task.dart` | 업무 (담당자·마감·상태·난이도·필요 역할·과제 유형) |
| `event.dart` | 일정 (팀 일정·개인 일정, 반복, 공개 여부) |
| `submission.dart` | 과제물 버전과 피드백 댓글 |
| `evaluation.dart` | AI 평가 결과 (항목 점수·근거·개선사항) |
| `post.dart` | 팀 게시판 글·댓글 (말머리 이슈·공지, 이슈 상태) |
| `app_notification.dart` | 알림 (종류·제목·눌렀을 때 갈 화면·팀·업무) |
| `ai_suggestion.dart` | AI 제안 (24, 지금은 앱 메모리만) |
| `model_utils.dart` | Firestore 값 읽기 도우미 (날짜·목록·종류 변환) |

### services/ — Firebase 연결 (화면은 직접 부르지 않고 data/team_store를 거침)

| 파일 | 내용 |
|---|---|
| `auth_service.dart` | Google 로그인·로그아웃, 내 프로필·설정 읽고 쓰기 |
| `team_service.dart` | 팀 목록 실시간 구독, 팀 만들기·참여·나가기·삭제, 팀원 역할 |
| `task_service.dart` | 업무 실시간 구독·만들기·수정·삭제 |
| `event_service.dart` | 일정 실시간 구독·만들기·수정·삭제 |
| `schedule_service.dart` | 07 내 시간표·시험기간 저장 (팀원 문서에도 같이) |
| `submission_service.dart` | 과제물 PDF를 Storage에 올리기·내려받기·버전 삭제 |
| `evaluation_service.dart` | AI 평가 결과 저장·구독·삭제 |
| `comment_service.dart` | 과제물 피드백 댓글 저장·구독·삭제 |
| `post_service.dart` | 팀 게시판 글·댓글, 이슈 상태 바꾸기 |
| `notification_service.dart` | 푸시 토큰 저장, 알림함 구독, 변경 알림 보내기, 푸시 눌렀을 때 업무 열기 |
| `gemini_service.dart` | Gemini 호출: 과제 AI 평가, 담당자 추천용 역할·난이도 판단, AI 도우미 |

### data/ — 앱 안 데이터 보관 (화면은 여기서만 읽고 씀)

| 파일 | 내용 |
|---|---|
| `temp_store.dart` | 로그인한 내 정보·내 팀 목록·설정 (00~07, 25) |
| `team_store.dart` | 지금 연 팀의 팀원·업무·일정·과제물·평가·게시판·알림 + 저장 함수 |
| `sample_team_data.dart` | 예시 데이터와 `useSampleData` 스위치 |

### logic/ — 계산 규칙 (화면에 숫자를 직접 쓰지 않음, test/에서 검사)

| 파일 | 내용 |
|---|---|
| `task_logic.dart` | 진행률, 마감 표시(D-1·지연), 그날 일정, 담당자 추천(역할 → 업무량 균형) |
| `metrics_logic.dart` | 마감 준수율, AI 평균 점수, 종합 점수 |
| `evaluation_logic.dart` | AI 평가 총점 계산, 근거 확인 필요 표시 |
| `schedule_logic.dart` | 한 달 달력, 일정 겹침, 회의 시간 찾기, 시간표 → 일정 변환 |

### utils/ — 작은 도우미

| 파일 | 내용 |
|---|---|
| `date_utils.dart` | 날짜 표시 (10/22 (목), 오늘, D-day) |
| `validators.dart` | 입력 확인 (이름·초대 코드 등) |
| `error_message.dart` | 오류를 원인별 안내 문장으로 (`friendlyError`) |

### widgets/ — 공통 부품 (`widgets.dart` 하나만 import)

| 파일 | 내용 |
|---|---|
| `widgets.dart` | 공통 부품 묶음 파일 |
| `app_button.dart` | 버튼 (남색·연한·테두리·위험, 크기) |
| `app_card.dart` | 흰 카드 |
| `app_badge.dart` | 작은 배지 (D-1, 팀장, 이슈 등) |
| `app_chip.dart` | 고르는 칩 (역할·난이도) |
| `app_input.dart` | 글자 입력칸 |
| `app_checkbox.dart` | 네모 체크박스 |
| `app_toggle.dart` | 켜기·끄기 스위치 |
| `app_tab_bar.dart` | 하단 탭 막대 |
| `app_top_bar.dart` | 위쪽 제목 줄 (뒤로가기·오른쪽 버튼) |
| `app_avatar.dart` | 이름 첫 글자 동그라미 |
| `app_notice.dart` | 안내 상자 |
| `ai_mark.dart` | AI 표시 남색 네모 |
| `ai_suggestion_card.dart` | 08 AI 제안 카드 |
| `link_row.dart` | 아이콘 + 제목 + 화살표 한 줄 (다른 화면으로 가는 줄) |
| `task_row.dart` | 업무 한 줄 (완료 동그라미·제목·마감 배지) |
| `weekly_schedule_grid.dart` | 07·25 주간 시간표 칸 |

### screens/ — 화면 (파일 맨 위 주석에 피그마 번호)

| 파일 | 화면 |
|---|---|
| `start/splash_screen.dart` | 00 스플래시 |
| `start/login_screen.dart` | 01 로그인 (Google) |
| `start/signup_screen.dart` | 02 프로필 설정 (첫 로그인) |
| `start/auth_widgets.dart` | 00~02에서 같이 쓰는 부품 |
| `team/team_list_screen.dart` | 03 팀 목록 |
| `team/team_create_screen.dart` | 04 팀 만들기 |
| `team/team_join_screen.dart` | 05 초대 코드로 참여 |
| `team/onboarding_roles_screen.dart` | 06 선호 역할 · 06-1 이 팀에서 맡을 역할 (25에서 오면 수정 모드) |
| `team/onboarding_schedule_screen.dart` | 07 내 일정 (시간표·시험기간, 25에서 오면 수정 모드) |
| `team/onboarding_widgets.dart` | 06·07 위쪽 진행 막대·제목 |
| `team/team_home_screen.dart` | 08 팀 홈 (진행률, 이번 주 일정, 담당 업무, 팀 게시판) |
| `task/task_list_screen.dart` | 09 업무 목록 (할 일·완료, 완료 체크는 담당자만) |
| `task/task_form_screen.dart` | 10 새 업무·수정 (과제 유형, AI 담당자 추천) |
| `task/task_detail_screen.dart` | 11 업무 상세 |
| `submission/submission_screen.dart` | 12 과제물 (올리기·버전·내려받기·삭제·피드백 댓글) |
| `evaluation/criteria_screen.dart` | 13 평가 기준 설정 (지금은 안 씀) |
| `evaluation/evaluation_progress_screen.dart` | 14 AI 평가 중 |
| `evaluation/evaluation_result_screen.dart` | 15 AI 평가 결과 요약 · 15-1 상세보기 |
| `metrics/my_metrics_screen.dart` | 16 나의 평가 지표 |
| `metrics/deadline_rate_screen.dart` | 17 팀원별 마감 준수율 |
| `metrics/ai_score_screen.dart` | 18 팀원별 AI 평가 점수 |
| `metrics/overall_score_screen.dart` | 19 팀원별 종합 점수 |
| `metrics/metrics_widgets.dart` | 16~19에서 같이 쓰는 카드·막대·범례 |
| `schedule/calendar_screen.dart` | 20 일정 (한 달 달력 + 그날 일정) |
| `schedule/event_detail_screen.dart` | 21 일정 상세 |
| `schedule/event_form_screen.dart` | 22 일정 추가·수정 (겹침 안내) |
| `ai/ai_assistant_screen.dart` | 23 AI 도우미 (회의 시간 찾기·업무량·진행 요약·담당자 추천) |
| `ai/ai_suggestion_screen.dart` | 24 AI 제안 승인 (바텀시트) |
| `etc/profile_screen.dart` | 25 마이페이지 (내 정보·선호 역할·내 일정·설정·팀 나가기·삭제·로그아웃) |
| `etc/member_roles_screen.dart` | 25-1 팀원 선호 역할 |
| `etc/notifications_screen.dart` | 26 알림 (누르면 해당 업무로) |
| `board/board_screen.dart` | 27 팀 게시판 |
| `board/post_form_sheet.dart` | 27-1 글쓰기 (바텀시트) |
| `board/post_detail_screen.dart` | 27-2 글 상세 (이슈 상태·댓글·다른 담당자 추천) |
| `board/board_widgets.dart` | 게시판에서 같이 쓰는 글 줄·배지 |
| `common/placeholder_screen.dart` | 아직 없는 화면 자리 (임시) |
| `dev/component_gallery_screen.dart` | 공통 부품 견본 (개발용, 01 로고 길게 누르기) |

### functions/ — 서버 (Cloud Functions, Node 22, 서울)

| 파일 | 내용 |
|---|---|
| `functions/index.js` | `sendDeadlineReminders`: 매일 9시 마감·지연 알림 저장 + 푸시 |
| | `cleanupDeletedTask`: 업무를 지우면 그 아래 댓글·과제물·평가·PDF 정리 |
| | `cleanupDeletedTeam`: 팀을 지우면 팀 아래 데이터 전부·PDF 정리 |

### test/ — 자동 테스트 (`flutter test`)

| 파일 | 내용 |
|---|---|
| `task_logic_test.dart` | 진행률·마감 표시·담당자 추천 |
| `metrics_logic_test.dart` | 마감 준수율·AI 평균·종합 점수 |
| `evaluation_logic_test.dart` | AI 평가 총점·근거 확인 |
| `schedule_logic_test.dart` | 달력·겹침·회의 시간 찾기 |
| `task_model_test.dart` | 업무 저장·불러오기 (과제 유형 포함) |
| `utils_test.dart` | 날짜 표시·입력 확인 |
| `widget_test.dart` | 기본 테스트 |

### 그 밖의 파일

| 파일 | 내용 |
|---|---|
| `pubspec.yaml` | 앱 이름·버전·사용하는 패키지 목록 |
| `analysis_options.yaml` | `flutter analyze` 검사 규칙 |
| `firebase.json` | Firebase 프로젝트·Functions 배포 설정 |
| `firestore.rules` | Firestore 보안 규칙 사본: 팀원만 읽기·쓰기, 완료 체크는 담당자만, 삭제는 쓴 사람만 등 (콘솔 적용본과 같음, 배포에는 안 씀) |
| `storage.rules` | Storage 보안 규칙 사본: 팀원만 읽기, PDF·14MB 이하·올린 사람 표시 필수, 삭제는 올린 사람만 |
| `android/app/google-services.json` | 안드로이드 Firebase 연결 설정 (공개용 값) |
