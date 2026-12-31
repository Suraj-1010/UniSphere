/// Tolerant readers for the JSON columns used by the social features.
abstract final class JsonMaps {
  static Map<String, String> strings(Object? raw) {
    if (raw is! Map) {
      return const <String, String>{};
    }
    return raw.map(
      (Object? k, Object? v) => MapEntry<String, String>('$k', '$v'),
    );
  }

  static Map<String, int> ints(Object? raw) {
    if (raw is! Map) {
      return const <String, int>{};
    }
    return <String, int>{
      for (final MapEntry<Object?, Object?> e in raw.entries)
        '${e.key}': int.tryParse('${e.value}') ?? 0,
    };
  }

  static Map<String, DateTime> dates(Object? raw) {
    if (raw is! Map) {
      return const <String, DateTime>{};
    }
    return <String, DateTime>{
      for (final MapEntry<Object?, Object?> e in raw.entries)
        if (date(e.value) case final DateTime d) '${e.key}': d,
    };
  }

  static List<String> list(Object? raw) {
    return raw is List
        ? raw.map((Object? e) => '$e').toList()
        : const <String>[];
  }

  static DateTime? date(Object? raw) {
    return raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
  }
}
