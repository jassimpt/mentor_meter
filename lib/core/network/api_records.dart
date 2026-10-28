/// The Next.js list routes return all records for the authenticated user.
/// Sorting, searching, date filters and pagination therefore run locally.
List<Map<String, dynamic>> selectRecords(
  dynamic response, {
  required String orderBy,
  required bool ascending,
  int? limit,
  int? offset,
  bool Function(Map<String, dynamic>)? where,
}) {
  var records = (response as List)
      .map((record) => Map<String, dynamic>.from(record as Map))
      .where((record) => where?.call(record) ?? true)
      .toList();
  records.sort((a, b) {
    final left = a[orderBy];
    final right = b[orderBy];
    final int comparison;
    if (left == null || right == null) {
      comparison = left == right ? 0 : (left == null ? -1 : 1);
    } else if (orderBy == 'review_score') {
      comparison = double.parse(left.toString())
          .compareTo(double.parse(right.toString()));
    } else {
      comparison = left.toString().compareTo(right.toString());
    }
    return ascending ? comparison : -comparison;
  });
  if (offset != null) records = records.skip(offset).toList();
  if (limit != null) records = records.take(limit).toList();
  return records;
}

bool matchesSearch(
    Map<String, dynamic> record, String search, List<String> fields) {
  final term = search.trim().toLowerCase();
  return fields.any((field) =>
      (record[field]?.toString() ?? '').toLowerCase().contains(term));
}

String dateOnly(DateTime date) => date.toIso8601String().split('T').first;

bool inDateRange(dynamic value, DateTime start, DateTime end) {
  final date = value.toString().split('T').first;
  return date.compareTo(dateOnly(start)) >= 0 &&
      date.compareTo(dateOnly(end)) <= 0;
}
