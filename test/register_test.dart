import 'package:excel/excel.dart' show Excel, TextCellValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jangadna/backend.dart';
import 'package:jangadna/export.dart';
import 'package:jangadna/main.dart';
import 'package:jangadna/register.dart';
import 'package:jangadna/voter.dart';

Voter sample(
  String name,
  String house,
  String voter, {
  String colony = 'Shanti Nagar',
  String gali = '3',
  int age = 0,
}) => Voter(voter, {
  Field.name: name,
  Field.father: 'Harish',
  Field.house: house,
  Field.gali: gali,
  Field.colony: colony,
  Field.bhaag: '01',
  Field.voter: voter,
}, createdAt: DateTime.now().toUtc().subtract(Duration(days: age)));

class MemoryStore implements RegisterStore {
  final rows = <Voter>[];
  @override
  Future<List<Voter>> load() async => List.of(rows);
  @override
  Future<Voter> save(Voter v) async {
    final id = v.id ?? v[Field.voter];
    rows.removeWhere((item) => item.id == id);
    final saved = Voter(id, v.fields, createdAt: DateTime.now());
    rows.add(saved);
    return saved;
  }

  @override
  Future<void> remove(String id) async => rows.removeWhere((v) => v.id == id);
}

void main() {
  test('natural address order and grouping consider the whole address', () {
    final ten = sample('Nita', '10', '010', gali: '12');
    final two = sample('Ram', '2', '100', age: 1);
    final other = sample('Mira', '2', '001', colony: 'Arjun Nagar');
    final rows = [ten, two, other]..sort(GroupBy.house.compare);
    expect(rows, [other, two, ten]);
    expect(GroupBy.gali.compare(two, ten), isNegative);
    expect(GroupBy.colony.compare(other, two), isNegative);
    expect(GroupBy.house.keyOf(other), isNot(GroupBy.house.keyOf(two)));
    expect(
      GroupBy.house.keyOf(two),
      GroupBy.house.keyOf(sample('Yash', '2', '042', colony: 'SHANTI NAGAR')),
    );
    expect(GroupBy.newest.compare(two, ten), isPositive);
    expect(two.matches(' harISH '), isTrue);
    expect(ten.matches('010'), isTrue);
  });
  test('India midnight is 18:30 UTC', () {
    expect(
      indiaDay(DateTime.utc(2026, 1, 1, 18, 29)),
      DateTime.utc(2026, 1, 1),
    );
    expect(
      indiaDay(DateTime.utc(2026, 1, 1, 18, 30)),
      DateTime.utc(2026, 1, 2),
    );
  });
  test(
    'Excel preserves all seven fields, script, leading zeroes and formula-like text',
    () {
      final rows = [
        sample('सीमा', '2/10', '0001'),
        sample('=2+2', '02-A', '0002'),
      ];
      final book = Excel.decodeBytes(workbook(rows));
      final sheet = book['Voters'];
      expect(sheet.maxRows, 3);
      expect(sheet.maxColumns, 7);
      for (var i = 0; i < rows.length; i++) {
        final cells = sheet.rows[i + 1];
        for (final f in Field.values) {
          expect(cells[f.index]!.value, isA<TextCellValue>());
          expect(cells[f.index]!.value.toString(), rows[i][f]);
        }
      }
    },
  );

  Future<void> open(WidgetTester t, MemoryStore store) async {
    t.view.physicalSize = const Size(360, 790);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: registerTheme(),
        home: RegisterPage(store: store, signOut: () async {}),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('full register, newest count, grouping, search and correction', (
    t,
  ) async {
    final store = MemoryStore()
      ..rows.addAll([
        sample('Shivani', '10', '42', age: 2),
        sample('Ashok', '2', '43'),
      ]);
    await open(t, store);
    expect(find.text('+1 added today'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await t.tap(find.text('House'));
    await t.pumpAndSettle();
    expect(find.text('House 2  ·  Gali 3  ·  Shanti Nagar'), findsWidgets);
    await t.enterText(find.byType(TextField), 'ash');
    await t.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
    await t.tap(find.text('Ashok'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey(Field.name)), 'Ashok Kumar');
    await t.tap(find.text('Save changes'));
    await t.pumpAndSettle();
    expect(find.text('Ashok Kumar'), findsOneWidget);
    await t.tap(find.text('Ashok Kumar'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Remove voter'));
    await t.pumpAndSettle();
    await t.tap(find.text('Remove'));
    await t.pumpAndSettle();
    expect(store.rows.length, 1);
  });
  testWidgets(
    'same-house entry keeps address and part, clears personal fields',
    (t) async {
      final store = MemoryStore();
      await open(t, store);
      await t.tap(find.text('Add voter'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save voter'));
      await t.pumpAndSettle();
      expect(find.text('Required'), findsNWidgets(7));
      final v = sample('Ravi', '2A', '042');
      for (final f in Field.values) {
        await t.enterText(find.byKey(ValueKey(f)), v[f]);
      }
      await t.pumpAndSettle();
      final btn = find.text('Save & add at same house');
      await t.ensureVisible(btn);
      await t.pumpAndSettle();
      await t.tap(btn);
      await t.pumpAndSettle();
      expect(store.rows.length, 1);
      expect(find.text('Ravi'), findsNothing);
      expect(find.text('042'), findsNothing);
      expect(find.text('2A'), findsOneWidget);
      expect(find.text('Shanti Nagar'), findsOneWidget);
      expect(find.text('01'), findsOneWidget);
    },
  );
}
