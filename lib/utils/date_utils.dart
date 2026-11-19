/// 날짜 표시 도우미.
///
/// 앱 곳곳에서 "12/11 (금)", "D-51" 같은 모양으로 날짜를 보여 줄 때 쓴다.
library;

const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// 요일 한 글자 (예: 금)
String weekdayKo(DateTime date) => _weekdays[date.weekday - 1];

/// 날짜만 남긴다 (시·분·초 제거) — 날짜 차이 계산용
DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// "12/11 (금)"
String formatMonthDayWeekday(DateTime date) =>
    '${date.month}/${date.day} (${weekdayKo(date)})';

/// "2026-12-11" (입력칸에 보여 줄 때)
String formatYmd(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

/// "10/14 ~ 10/16"
String formatRange(DateTime start, DateTime end) =>
    '${start.month}/${start.day} ~ ${end.month}/${end.day}';

/// 마감까지 남은 날 표시.
/// - 남았으면 "D-51"
/// - 오늘이면 "D-day"
/// - 지났으면 "D+3"
String dDayLabel(DateTime due, {DateTime? today}) {
  final base = dateOnly(today ?? DateTime.now());
  final diff = dateOnly(due).difference(base).inDays;
  if (diff > 0) return 'D-$diff';
  if (diff == 0) return 'D-day';
  return 'D+${-diff}';
}

/// "18:00" (시:분, 두 자리)
String formatTime(DateTime date) {
  final h = date.hour.toString().padLeft(2, '0');
  final m = date.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// "10/26 (월) 23:59"
String formatMonthDayWeekdayTime(DateTime date) =>
    '${formatMonthDayWeekday(date)} ${formatTime(date)}';

/// 두 날짜가 같은 날인지 (시·분은 무시)
bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
