import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../screens/ai/ai_assistant_screen.dart';
import '../screens/ai/ai_suggestion_screen.dart';
import '../screens/board/board_screen.dart';
import '../screens/board/post_detail_screen.dart';
import '../screens/dev/component_gallery_screen.dart';
import '../screens/etc/member_roles_screen.dart';
import '../screens/etc/notifications_screen.dart';
import '../screens/etc/profile_screen.dart';
import '../screens/evaluation/criteria_screen.dart';
import '../screens/evaluation/evaluation_progress_screen.dart';
import '../screens/evaluation/evaluation_result_screen.dart';
import '../screens/metrics/ai_score_screen.dart';
import '../screens/metrics/deadline_rate_screen.dart';
import '../screens/metrics/my_metrics_screen.dart';
import '../screens/metrics/overall_score_screen.dart';
import '../screens/schedule/calendar_screen.dart';
import '../screens/schedule/event_detail_screen.dart';
import '../screens/schedule/event_form_screen.dart';
import '../screens/start/login_screen.dart';
import '../screens/start/signup_screen.dart';
import '../screens/start/splash_screen.dart';
import '../screens/submission/submission_screen.dart';
import '../screens/task/task_detail_screen.dart';
import '../screens/task/task_form_screen.dart';
import '../screens/task/task_list_screen.dart';
import '../screens/team/onboarding_roles_screen.dart';
import '../screens/team/onboarding_schedule_screen.dart';
import '../screens/team/team_create_screen.dart';
import '../screens/team/team_home_screen.dart';
import '../screens/team/team_join_screen.dart';
import '../screens/team/team_list_screen.dart';
import 'main_shell.dart';
import 'routes.dart';

/// 앱 전체 화면 지도.
///
/// - 하단 탭이 있는 화면(08 홈, 09 업무, 23 AI, 20 일정, 16~19 지표)은 MainShell 안에 있다.
/// - 나머지 화면은 하단 탭 없이 전체 화면으로 열린다.
///
/// 새 화면을 추가하려면: routes.dart에 주소 추가 → 아래 목록에 GoRoute 추가.
final appRouter = GoRouter(
  initialLocation: Routes.splash,
  routes: [
    // ── 1. 시작하기 · 팀 참여 ──
    GoRoute(path: Routes.splash, builder: (context, state) => const SplashScreen()),
    GoRoute(path: Routes.login, builder: (context, state) => const LoginScreen()),
    GoRoute(path: Routes.signup, builder: (context, state) => const SignupScreen()),
    GoRoute(path: Routes.teams, builder: (context, state) => const TeamListScreen()),
    GoRoute(path: Routes.teamCreate, builder: (context, state) => const TeamCreateScreen()),
    GoRoute(
      path: Routes.teamJoin,
      // 주소 뒤 ?code=A7K2Q9 로 받은 초대 코드를 화면에 넘긴다.
      builder: (context, state) =>
          TeamJoinScreen(code: state.uri.queryParameters['code']),
    ),
    GoRoute(
      path: Routes.onboardingRoles,
      // ?edit=1 이면 마이페이지에서 들어온 수정 모드
      builder: (context, state) =>
          OnboardingRolesScreen(editMode: state.uri.queryParameters['edit'] == '1'),
    ),
    // 06-1: 팀을 만들거나 참여할 때마다 이 팀에서 맡을 역할 확인
    // 주의: '/teams/new', '/teams/join'이 위에 있어서 먼저 찾아진다.
    GoRoute(
      path: '/teams/:teamId/roles',
      builder: (context, state) =>
          OnboardingRolesScreen(teamId: state.pathParameters['teamId']),
    ),
    GoRoute(
      path: Routes.onboardingSchedule,
      // ?next=home 이면 끝난 뒤 팀 홈으로, 아니면 팀 목록으로
      builder: (context, state) => OnboardingScheduleScreen(
        goHomeAfter: state.uri.queryParameters['next'] == 'home',
        editMode: state.uri.queryParameters['edit'] == '1',
      ),
    ),

    // ── 하단 탭 5개 ──
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          MainShell(navigationShell: navigationShell),
      branches: [
        // 0. 홈
        StatefulShellBranch(routes: [
          GoRoute(
            path: Routes.home,
            builder: (context, state) => const TeamHomeScreen(),
            routes: [
              // 27 팀 게시판 (홈 탭 안에서 열려 하단 탭이 그대로 보인다)
              GoRoute(path: 'board', builder: (context, state) => const BoardScreen()),
            ],
          ),
        ]),
        // 1. 업무
        StatefulShellBranch(routes: [
          GoRoute(path: Routes.tasks, builder: (context, state) => const TaskListScreen()),
        ]),
        // 2. AI
        StatefulShellBranch(routes: [
          GoRoute(
            path: Routes.ai,
            // ?ask=meeting 이면 들어오자마자 회의 시간을 찾아 준다
            builder: (context, state) => AiAssistantScreen(ask: state.uri.queryParameters['ask']),
          ),
        ]),
        // 3. 일정
        StatefulShellBranch(routes: [
          GoRoute(
            path: Routes.schedule,
            // ?date=2026-10-26 이면 그 날짜를 고른 채로 연다
            builder: (context, state) =>
                CalendarScreen(date: DateTime.tryParse(state.uri.queryParameters['date'] ?? '')),
          ),
        ]),
        // 4. 지표 (17~19는 지표 탭 안에서 열려 하단 탭이 그대로 보인다)
        StatefulShellBranch(routes: [
          GoRoute(
            path: Routes.metrics,
            builder: (context, state) => const MyMetricsScreen(),
            routes: [
              GoRoute(path: 'deadline', builder: (context, state) => const DeadlineRateScreen()),
              GoRoute(path: 'ai-scores', builder: (context, state) => const AiScoreScreen()),
              GoRoute(path: 'overall', builder: (context, state) => const OverallScoreScreen()),
            ],
          ),
        ]),
      ],
    ),

    // ── 2. 업무 · 과제 평가 (하단 탭 없이 전체 화면) ──
    // 주의: 'new'가 ':taskId'보다 먼저 있어야 '/tasks/new'가 새 업무 화면으로 간다.
    GoRoute(
      path: Routes.taskNew,
      builder: (context, state) =>
          TaskFormScreen(initialTitle: state.uri.queryParameters['title']),
    ),
    GoRoute(
      path: '/tasks/:taskId',
      builder: (context, state) => TaskDetailScreen(taskId: _id(state, 'taskId')),
      routes: [
        GoRoute(
          path: 'edit',
          builder: (context, state) => TaskFormScreen(taskId: _id(state, 'taskId')),
        ),
        GoRoute(
          path: 'submission',
          builder: (context, state) => SubmissionScreen(taskId: _id(state, 'taskId')),
        ),
        GoRoute(
          path: 'criteria',
          builder: (context, state) => CriteriaScreen(taskId: _id(state, 'taskId')),
        ),
        GoRoute(
          path: 'evaluate',
          builder: (context, state) => EvaluationProgressScreen(
            taskId: _id(state, 'taskId'),
            version: int.tryParse(state.uri.queryParameters['v'] ?? ''),
          ),
        ),
        GoRoute(
          path: 'result',
          // ?v=1 이면 v1 평가 결과
          builder: (context, state) => EvaluationResultScreen(
            taskId: _id(state, 'taskId'),
            version: int.tryParse(state.uri.queryParameters['v'] ?? ''),
          ),
        ),
        GoRoute(
          path: 'result-detail',
          // 15-1 상세보기. ?v=1 이면 v1 평가
          builder: (context, state) => EvaluationDetailScreen(
            taskId: _id(state, 'taskId'),
            version: int.tryParse(state.uri.queryParameters['v'] ?? ''),
          ),
        ),
      ],
    ),

    // ── 4. 일정 · AI (전체 화면) ──
    GoRoute(
      path: Routes.eventNew,
      builder: (context, state) =>
          EventFormScreen(date: DateTime.tryParse(state.uri.queryParameters['date'] ?? '')),
    ),
    GoRoute(
      path: '/schedule/:eventId',
      builder: (context, state) => EventDetailScreen(eventId: _id(state, 'eventId')),
      routes: [
        GoRoute(
          path: 'edit',
          builder: (context, state) => EventFormScreen(eventId: _id(state, 'eventId')),
        ),
      ],
    ),
    // 27-2 게시글 상세 (하단 탭 없이 전체 화면)
    GoRoute(
      path: '/posts/:postId',
      builder: (context, state) => PostDetailScreen(postId: _id(state, 'postId')),
    ),
    GoRoute(
      path: Routes.aiSuggestion,
      // 24는 바텀시트 모양이라 뒤 화면(팀 홈)이 비쳐 보이게 투명한 페이지로 연다.
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        opaque: false,
        barrierDismissible: false, // 막(어두운 부분)을 누르면 닫히는 건 화면 안에서 처리
        barrierColor: Colors.transparent,
        child: const AiSuggestionScreen(),
        transitionsBuilder: (context, animation, secondary, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    ),

    // ── 5. 기타 ──
    GoRoute(
      path: Routes.profile,
      builder: (context, state) => const ProfileScreen(),
      routes: [
        GoRoute(path: 'members', builder: (context, state) => const MemberRolesScreen()),
      ],
    ),
    GoRoute(
      path: Routes.notifications,
      builder: (context, state) => const NotificationsScreen(),
    ),

    // ── 개발 확인용 ──
    GoRoute(
      path: Routes.gallery,
      builder: (context, state) => const ComponentGalleryScreen(),
    ),
  ],
  // 없는 주소로 가면 보여 줄 화면
  errorBuilder: (context, state) => Scaffold(
    body: Center(child: Text('화면을 찾을 수 없어요\n${state.uri}', textAlign: TextAlign.center)),
  ),
);

/// 주소 안의 id 값을 꺼낸다. (예: '/tasks/abc' → 'abc')
String _id(GoRouterState state, String name) => state.pathParameters[name] ?? '';
