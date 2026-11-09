import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/schedule_logic.dart';

/// 일정 계산 규칙 테스트 (logic/schedule_logic.dart). 실행: flutter test
void main() {
  final events = sampleEvents();
  final today = sampleToday; // 2026-10-21 (수)

  test('2026년 10월 달력: 1일은 목요일 → 앞에 빈 칸 4개, 5줄', () {
    final cells = monthGrid(DateTime(2026, 10));
    expect(cells.take(4).every((c) => c == null), isTrue);
    expect(cells[4], DateTime(2026, 10, 1));
    expect(cells.length, 35);
  });

  test('날짜·시간 글자', () {
    expect(formatLongDate(DateTime(2026, 10, 21)), '10월 21일 수요일');
    final meeting = events.firstWhere((e) => e.id == 'e-t21');
    expect(formatEventTime(meeting), '18:00 – 19:00');
  });

  test('21일 18시 팀 일정 → 팀원 B 일정과 겹침 (22 안내)', () {
    final owners = conflictOwners(
      DateTime(2026, 10, 21, 18),
      DateTime(2026, 10, 21, 19),
      events,
      exceptOwner: 'me',
    );
    expect(owners, ['b']);
  });

  test('회의 후보: 다음 주 평일 저녁 1개 + 주말 오후 1개 = 10/26 (월) 19:00, 10/31 (토) 14:00', () {
    final slots = findMeetingSlots(events, today);
    expect(slots, [DateTime(2026, 10, 26, 19), DateTime(2026, 10, 31, 14)]);
  });
}
