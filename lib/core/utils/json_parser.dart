/// Đọc giá trị vô hướng từ JSON (kiểu `dynamic`) mà không bao giờ ném lỗi.
///
/// Backend có lúc trả lệch kiểu (id dạng số, số dạng `3.0` hoặc `"3"`, bool
/// dạng `"true"`). Gán thẳng `json['key']` vào trường có kiểu sẽ ném
/// `TypeError` lúc chạy; `?? default` chỉ đỡ được `null`.
///
/// Cách dùng (cùng kiểu với `DateParser`):
/// ```dart
/// id: JsonParser.parseString(json['id']) ?? '',
/// played: JsonParser.parseInt(json['played']) ?? 0,
/// ```
///
/// Mọi hàm trả `null` khi không đọc được, để nơi gọi giữ giá trị mặc định cũ.
class JsonParser {
  const JsonParser._();

  /// `String` giữ nguyên; `num`/`bool` đổi bằng `toString()`; còn lại `null`.
  static String? parseString(Object? value) {
    if (value is String) return value;
    if (value is int || value is bool) return value.toString();
    if (value is double) {
      if (!value.isFinite) return null;
      return value == value.truncateToDouble()
          ? value.toInt().toString()
          : value.toString();
    }
    return null;
  }

  /// `int` giữ nguyên; `double` hữu hạn cắt phần thập phân; chuỗi số được parse.
  static int? parseInt(Object? value) {
    if (value is int) return value;
    if (value is double) return value.isFinite ? value.toInt() : null;
    if (value is String) {
      final text = value.trim();
      final asInt = int.tryParse(text);
      if (asInt != null) return asInt;
      final asDouble = double.tryParse(text);
      return asDouble != null && asDouble.isFinite ? asDouble.toInt() : null;
    }
    return null;
  }

  /// `num` hữu hạn đổi sang `double`; chuỗi số được parse.
  static double? parseDouble(Object? value) {
    if (value is num) {
      final result = value.toDouble();
      return result.isFinite ? result : null;
    }
    if (value is String) {
      final result = double.tryParse(value.trim());
      return result != null && result.isFinite ? result : null;
    }
    return null;
  }

  /// `bool` giữ nguyên; `"true"`/`"false"` (không phân biệt hoa thường) và
  /// số `1`/`0` được chấp nhận; còn lại `null`.
  static bool? parseBool(Object? value) {
    if (value is bool) return value;
    if (value is num) {
      if (value == 1) return true;
      if (value == 0) return false;
      return null;
    }
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case '1':
          return true;
        case 'false':
        case '0':
          return false;
      }
    }
    return null;
  }

  /// Object JSON lồng nhau: `Map` đổi sang `Map<String, dynamic>` (khoá đổi
  /// bằng `toString()`); còn lại `null`. Dùng thay cho `json['user']?['id']`,
  /// vốn ném lỗi khi `json['user']` là chuỗi hoặc số.
  static Map<String, dynamic>? parseMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return {
        for (final entry in value.entries) entry.key.toString(): entry.value,
      };
    }
    return null;
  }

  /// Chuỗi ISO 8601 hoặc `DateTime`. KHÔNG gọi `.toLocal()`: nơi gọi tự quyết
  /// múi giờ như code cũ (khác `DateParser`, vốn luôn đổi sang giờ máy).
  static DateTime? parseDateTime(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value.trim());
    return null;
  }
}
