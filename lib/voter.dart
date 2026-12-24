import 'package:collection/collection.dart';

enum Field {
  name('name', 'Name'),
  father('father_name', "Father’s name"),
  house('house_no', 'House no.'),
  gali('gali_no', 'Gali no.'),
  colony('colony_name', 'Colony name'),
  bhaag('bhaag_no', 'Bhaag no.'),
  voter('voter_no', 'Voter no.');

  const Field(this.key, this.label);
  final String key, label;
  int get limit => switch (this) {
    name || father || colony => 120,
    _ => 40,
  };
}

class Voter {
  Voter(this.id, Map<Field, String> data, {this.createdAt})
    : fields = Map.unmodifiable({
        for (final f in Field.values) f: data[f]!.trim(),
      });
  factory Voter.fromJson(Map<String, dynamic> row) => Voter(row['id'], {
    for (final f in Field.values) f: row[f.key] as String,
  }, createdAt: DateTime.parse(row["created_at"]));

  final String? id;
  final DateTime? createdAt;
  final Map<Field, String> fields;
  String operator [](Field field) => fields[field]!;
  Map<String, String> toJson() => {
    for (final f in Field.values) f.key: this[f],
  };
  late final _normalized = fields.map((f, s) => MapEntry(f, s.toLowerCase()));
  String normalized(Field f) => _normalized[f]!;
  late final address = (
    normalized(Field.colony),
    normalized(Field.gali),
    normalized(Field.house),
  );
  late final _search = _normalized.values.join(' ');
  bool matches(String query) => _search.contains(query.trim().toLowerCase());
}

enum GroupBy {
  newest("Newest", []),
  house('House', [Field.house, Field.colony, Field.gali]),
  gali('Gali', [Field.gali, Field.colony, Field.house]),
  colony('Colony', [Field.colony, Field.gali, Field.house]);

  const GroupBy(this.label, this.order);
  final String label;
  final List<Field> order;

  Object keyOf(Voter v) => switch (this) {
    newest => indiaDay(v.createdAt!),
    house => v.address,
    gali => (v.address.$1, v.address.$2),
    colony => v.address.$1,
  };

  String heading(Voter v) => switch (this) {
    newest => dayLabel(indiaDay(v.createdAt!)),
    house =>
      'House ${v[Field.house]}  ·  Gali ${v[Field.gali]}  ·  ${v[Field.colony]}',
    gali => 'Gali ${v[Field.gali]}  ·  ${v[Field.colony]}',
    colony => v[Field.colony],
  };

  List<Field> get _sortFields => [
    ...order,
    Field.name,
    Field.bhaag,
    Field.voter,
  ];
  int compare(Voter a, Voter b) {
    if (this == newest) {
      final time = b.createdAt!.compareTo(a.createdAt!);
      if (time != 0) return time;
    }
    for (final f in _sortFields) {
      final diff = compareNatural(a.normalized(f), b.normalized(f));
      if (diff != 0) return diff;
    }
    return 0;
  }
}

// All devices use the same calendar day for the neighbourhood in India.
DateTime indiaDay(DateTime time) {
  final local = time.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(local.year, local.month, local.day);
}

String dayLabel(DateTime day) {
  final today = indiaDay(DateTime.now());
  if (day == today) return 'Today';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}
