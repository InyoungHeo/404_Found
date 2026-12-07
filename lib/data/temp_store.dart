import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// 로그인한 "나"의 정보를 앱 메모리에 들고 있는 곳 (00~07, 25).
///
/// 원본은 Firestore에 있고, 여기는 화면에서 빨리 쓰려고 꺼내 둔 복사본이다.
/// - 로그인할 때 users/{uid}에서 불러온다 (AuthService.loadMyProfile)
/// - 내 팀 목록은 TeamService.start()가 실시간으로 채운다
/// - 로그아웃하면 clear()로 비운다 (Firestore 원본은 그대로)
/// - 25 설정 스위치 중 "마감 리마인드"·"팀 변경 알림"은 아직 Firestore에 저장하지 않는다
///
/// ValueNotifier: 값이 바뀌면 그 값을 보고 있는 화면이 자동으로 다시 그려진다.
class TempStore {
  TempStore._();

  /// 내 이름 (회원가입에서 입력)
  static final ValueNotifier<String> myName = ValueNotifier('[이름]');

  /// 내 이메일 (회원가입에서 입력)
  static final ValueNotifier<String> myEmail = ValueNotifier('');

  // ── 마이페이지(25) 설정 ──
  /// 일정 내용 공개 (끄면 팀원에게 "내용 비공개")
  static final ValueNotifier<bool> showEventDetails = ValueNotifier(false);

  /// 마감 리마인드 받기 (D-3 · D-1 · 당일, 지연 알림은 항상 감)
  static final ValueNotifier<bool> remindDeadline = ValueNotifier(true);

  /// 팀 변경 · 피드백 알림 받기
  static final ValueNotifier<bool> notifyTeamChanges = ValueNotifier(true);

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

  /// 로그아웃할 때 앱이 기억해 둔 "내 정보 복사본"을 처음 상태로 비운다.
  ///
  /// ⚠️ Firestore에 저장된 원본(이름·선호 역할·팀·팀원 정보)은 지우지 않는다.
  /// 다시 로그인하면 Firestore에서 다시 불러온다. (AuthService.loadMyProfile, TeamService.start)
  /// 다른 계정으로 로그인했을 때 앞 사람의 역할·일정이 섞여 저장되지 않게 하려는 것이다.
  /// 내 일정(07)·설정 스위치(25)는 아직 Firestore에 없어서 로그아웃하면 사라진다.
  /// TODO(Firebase 연결 후): 내 일정·설정도 users/{uid}에 저장하고 로그인할 때 불러오기
  static void clear() {
    myName.value = '[이름]';
    myEmail.value = '';
    showEventDetails.value = false;
    remindDeadline.value = true;
    notifyTeamChanges.value = true;
    myRoles.value = const [];
    myWeeklyCells.value = const {};
    myPeriods.value = const [];
    myTeams.value = const [];
    teamRoles.clear();
  }

  /// 내 일정(07)을 한 번이라도 입력했는지
  static bool get hasMySchedule =>
      myWeeklyCells.value.isNotEmpty || myPeriods.value.isNotEmpty;

  /// 팀 id로 내 팀 찾기 (없으면 null)
  static Team? teamById(String teamId) {
    for (final team in myTeams.value) {
      if (team.id == teamId) return team;
    }
    return null;
  }

  /// 팀 id로 팀 이름 찾기 (없으면 '팀')
  static String teamName(String teamId) {
    for (final team in myTeams.value) {
      if (team.id == teamId) return team.name;
    }
    return '팀';
  }

  /// 6자리 초대 코드를 만든다.
  /// 헷갈리는 글자(0과 O, 1과 I)는 뺀다.
  static String generateInviteCode([Random? random]) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = random ?? Random();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
