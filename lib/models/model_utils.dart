/// Firestore 값을 안전하게 꺼내는 도우미 함수
library;

/// 날짜 값을 DateTime으로 (DateTime, 밀리초 숫자, Timestamp 지원, 그 밖에는 null)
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

/// 이름으로 enum 값 찾기 (모르는 값이면 기본값)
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
