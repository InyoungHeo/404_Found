import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// ⚠️ 임시 저장소 (앱을 끄면 사라진다).
///
/// Firebase를 연결하기 전까지 화면끼리 데이터를 주고받으려고 만든 것이다.
/// 묶음 B에서 Firestore(실제 데이터베이스)로 바꾸면 이 파일은 지운다.
///
/// ValueNotifier: 값이 바뀌면 그 값을 보고 있는 화면이 자동으로 다시 그려진다.
class TempStore {
  TempStore._();

  /// 내 이름 (회원가입에서 입력)
  static final ValueNotifier<String> myName = ValueNotifier('[이름]');

  /// 내 선호 역할 (06)
  static final ValueNotifier<List<String>> myRoles = ValueNotifier(const []);

  /// 매주 반복 일정으로 칠한 칸 (07) — {칸 번호: 일정 이름(수업·알바·기타 이름)}
  static final ValueNotifier<Map<int, String>> myWeeklyCells = ValueNotifier(const {});

  /// 시험기간 · 특정 날짜 일정 (07)
  static final ValueNotifier<List<Event>> myPeriods = ValueNotifier(const []);

  /// 내가 참여 중인 팀 목록 (03 / 03-1)
  static final ValueNotifier<List<Team>> myTeams = ValueNotifier(const []);

  /// 팀별로 고른 역할 (06-1) — {팀 id: 역할 목록}
  static final Map<String, List<String>> teamRoles = {};

  /// 내 일정(07)을 한 번이라도 입력했는지
  static bool get hasMySchedule =>
      myWeeklyCells.value.isNotEmpty || myPeriods.value.isNotEmpty;

  /// 팀 id로 팀 이름 찾기 (없으면 '팀')
  static String teamName(String teamId) {
    for (final team in [...myTeams.value, sampleTeam]) {
      if (team.id == teamId) return team.name;
    }
    return '팀';
  }

  /// 오늘 마감 업무 수 (03-1 위쪽 카드) — 업무 기능을 만들면 실제 값으로 바뀐다
  static int todayDueCount = 1;

  /// 예시 팀원 이름 (uid → 이름)
  static const Map<String, String> memberNames = {
    'me': '나',
    'b': '팀원 B',
    'c': '팀원 C',
  };

  /// 초대 코드로 찾을 수 있는 예시 팀
  static final Team sampleTeam = Team(
    id: 'sample-team',
    name: '404_FOUND',
    course: '데이터사이언스 캡스톤',
    ownerId: 'c',
    memberIds: const ['c', 'b'],
    inviteCode: 'A7K2Q9',
    finalDueAt: DateTime(2026, 12, 11),
  );

  /// 새 팀을 만든다 (04). 만든 사람이 팀장이 된다.
  static Team createTeam({
    required String name,
    String? course,
    DateTime? finalDueAt,
  }) {
    final team = Team(
      id: 'team-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      course: course,
      ownerId: 'me',
      memberIds: const ['me'],
      inviteCode: generateInviteCode(),
      finalDueAt: finalDueAt,
      createdAt: DateTime.now(),
    );
    myTeams.value = [...myTeams.value, team];
    return team;
  }

  /// 초대 코드로 팀을 찾는다 (05). 못 찾으면 예시 팀을 보여 준다.
  static Team findTeamByCode(String code) {
    for (final team in myTeams.value) {
      if (team.inviteCode == code) return team;
    }
    return sampleTeam;
  }

  /// 팀에 참여한다 (05)
  static void joinTeam(Team team) {
    if (myTeams.value.any((t) => t.id == team.id)) return;
    final joined = Team(
      id: team.id,
      name: team.name,
      course: team.course,
      ownerId: team.ownerId,
      memberIds: [...team.memberIds, 'me'],
      inviteCode: team.inviteCode,
      finalDueAt: team.finalDueAt,
      createdAt: team.createdAt,
    );
    myTeams.value = [...myTeams.value, joined];
  }

  /// 6자리 초대 코드를 만든다.
  /// 헷갈리는 글자(0과 O, 1과 I)는 뺀다.
  static String generateInviteCode([Random? random]) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = random ?? Random();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
