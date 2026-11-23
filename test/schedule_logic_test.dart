import 'package:flutter_test/flutter_test.dart';
import 'package:teamaplus/data/sample_team_data.dart';
import 'package:teamaplus/logic/schedule_logic.dart';
import 'package:teamaplus/logic/task_logic.dart';
import 'package:teamaplus/models/models.dart';

/// 일정 계산 규칙 테스트 (logic/schedule_logic.dart). 실행: flutter test
void main() {
  final events = demoEvents();
  final today = demoToday; // 2026-10-21 (수)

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
  test('회의 후보: 다음 주 평일 저녁 2개 + 주말 오후 1개 (최대 3개, 날짜 순)', () {
    final slots = findMeetingSlots(events, today);
    expect(slots.length, lessThanOrEqualTo(3));
    expect(slots.first, DateTime(2026, 10, 26, 19)); // 첫 후보는 예전과 같음
    expect(slots, contains(DateTime(2026, 10, 31, 14))); // 주말 후보도 들어 있음
    // 모든 후보는 정말 모두 비어 있는 시간
    for (final s in slots) {
      expect(
        isEveryoneFree(s, s.add(const Duration(hours: 1)), events),
        isTrue,
      );
    }
  });
  test('회의 후보: 주말 오후 2시가 막혀 있으면 오전 11시를 찾는다', () {
    final busy = [
      ...events,
      Event(
        id: 'weekend-busy',
        title: '주말 알바',
        type: EventType.personal,
        ownerId: 'b',
        startAt: DateTime(2026, 10, 31, 13),
        endAt: DateTime(2026, 11, 1, 18),
      ),
    ];
    final slots = findMeetingSlots(busy, today);
    expect(slots, contains(DateTime(2026, 10, 31, 11)));
  });

  group('매주 반복 일정', () {
    // 10/5(월) 10~12시 수업, 매주 반복
    final lecture = Event(
      id: 'w1',
      title: '수업',
      type: EventType.personal,
      ownerId: 'me',
      startAt: DateTime(2026, 10, 5, 10),
      endAt: DateTime(2026, 10, 5, 12),
      repeat: EventRepeat.weekly,
    );

    test('같은 요일마다 보이고, 시작 전·다른 요일에는 안 보인다', () {
      expect(
        eventsOn([lecture], DateTime(2026, 10, 19)).single.startAt,
        DateTime(2026, 10, 19, 10),
      );
      expect(eventsOn([lecture], DateTime(2026, 9, 28)), isEmpty); // 시작 전 월요일
      expect(eventsOn([lecture], DateTime(2026, 10, 20)), isEmpty); // 화요일
    });

    test('다음 주 월요일 10시 팀 일정과 겹친다', () {
      final owners = conflictOwners(
        DateTime(2026, 10, 26, 11),
        DateTime(2026, 10, 26, 12),
        [lecture],
      );
      expect(owners, ['me']);
    });

    test('시간표 칸 → 이어진 같은 이름끼리 한 일정으로', () {
      final monday = DateTime(2026, 10, 19);
      final cells = {
        1 * 24 + 10: '수업', 1 * 24 + 11: '수업', // 화 10~12 수업
        1 * 24 + 12: '알바', // 화 12~13 알바 (이름이 바뀌면 따로)
        5 * 24 + 14: '스터디', // 토 14~15 스터디
      };
      final list = weeklyCellsToEvents(
        cells,
        ownerId: 'me',
        anchorMonday: monday,
      );
      expect(list.length, 3);
      final lecture = list.firstWhere((e) => e.title == '수업');
      expect(lecture.startAt, DateTime(2026, 10, 20, 10));
      expect(lecture.endAt, DateTime(2026, 10, 20, 12));
      expect(lecture.repeat, EventRepeat.weekly);
    });
  });
}
