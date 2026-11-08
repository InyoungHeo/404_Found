/// 모델에서 같이 쓰는 작은 도우미 함수들.
///
/// Firestore에서 읽은 값은 형식이 섞여 있을 수 있어서(없음, 숫자, 시간 등)
/// 안전하게 꺼내는 함수를 한 곳에 모았다.
library;

/// 날짜 값을 DateTime으로 바꾼다.
///
/// - DateTime이면 그대로
/// - 숫자면 밀리초로 보고 변환
/// - Firestore의 Timestamp면 toDate()로 변환 (Firebase 연결 후 사용)
/// - 그 밖에는 null
DateTime? readDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.tryParse(value);
  try {
    // Firestore Timestamp는 toDate() 함수를 가지고 있다.
    final converted = (value as dynamic).toDate();
    if (converted is DateTime) return converted;
  } catch (_) {
    // toDate가 없는 값이면 무시
  }
  return null;
}

/// 글자 목록을 꺼낸다. 없거나 형식이 다르면 빈 목록.
List<String> readStringList(Object? value) {
  if (value is List) return value.map((e) => e.toString()).toList();
  return const [];
}

/// 이름(문자열)으로 enum 값을 찾는다. 모르는 값이면 기본값.
///
/// 예: `readEnum(TaskStatus.values, map['status'], TaskStatus.todo)`
T readEnum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// 숫자를 double로 꺼낸다. 없으면 기본값.
double readDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return fallback;
}

/// 숫자를 int로 꺼낸다. 없으면 기본값.
int readInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return fallback;
}
