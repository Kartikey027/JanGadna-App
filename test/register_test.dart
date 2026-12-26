import 'package:excel/excel.dart' show Excel, TextCellValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jangadna/backend.dart';
import 'package:jangadna/language.dart';
import 'package:jangadna/confirmation.dart';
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
  Field.mobile: '9000000000',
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
  test('Excel preserves voter fields, script, leading zeroes and formula-like text', () {
    final rows = [
      sample('सीमा', '2/10', '0001'),
      sample('=2+2', '02-A', '0002'),
    ];
    final book = Excel.decodeBytes(workbook(rows));
    final sheet = book['Voters'];
    expect(sheet.maxRows, 3);
    expect(sheet.maxColumns, 10);
    for (var i = 0; i < rows.length; i++) {
      final cells = sheet.rows[i + 1];
      for (final f in Field.values.where((f) => f != Field.aadhaar)) {
        expect(cells[f.index]!.value, isA<TextCellValue>());
        expect(cells[f.index]!.value.toString(), rows[i][f]);
      }
    }
  });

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

  testWidgets('without ID asks for Aadhaar and mobile only as identifiers', (
    t,
  ) async {
    await open(t, MemoryStore());
    await t.tap(find.text('Without voter ID (0)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add voter'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey(Field.mobile)), findsOneWidget);
    expect(find.byKey(const ValueKey(Field.aadhaar)), findsOneWidget);
    expect(find.byKey(const ValueKey(Field.bhaag)), findsNothing);
    expect(find.byKey(const ValueKey(Field.voter)), findsNothing);
  });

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
    await t.ensureVisible(find.text('Ashok'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ashok'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey(Field.name)), 'Ashok Kumar');
    await t.ensureVisible(find.text('Save changes'));
    await t.pumpAndSettle();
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
      await t.ensureVisible(find.text('Save voter'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save voter'));
      await t.pumpAndSettle();
      expect(find.text('Required'), findsNWidgets(8));
      final v = sample('Ravi', '2A', '042');
      for (final f in Field.values.where((f) => f != Field.aadhaar)) {
        await t.ensureVisible(find.byKey(ValueKey(f)));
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
  test('only original signup links for this project are accepted', () {
    const hash = 'pkce_0123456789abcdef0123456789abcdef0123456789abcdef';
    const path =
        '/auth/v1/verify?token=$hash&type=signup&redirect_to=http%3A%2F%2Flocalhost';
    expect(signupToken('$projectUrl$path'), hash);
    expect(signupToken('https://example.invalid$path'), isNull);
    expect(signupToken('$projectUrl$path&type=signup'), isNull);
    expect(
      signupToken('$projectUrl$path'.replaceFirst('signup', 'recovery')),
      isNull,
    );
    expect(signupToken('http://localhost:3000/?code=invalid'), isNull);
    expect(signupToken('https:///test'), isNull);
  });

  test('Hindi export translates headers and retains entered spellings', () {
    final v = sample('अंजलि', '2A', '001', colony: 'शान्ति नगर');
    final sheet = Excel.decodeBytes(workbook([v], hindi: true))['मतदाता'];
    expect(sheet.rows.first.map((c) => c!.value.toString()), [
      'नाम',
      'पिता/पति का नाम',
      'मकान नं.',
      'गली नं.',
      'कॉलोनी का नाम',
      'भाग नं.',
      'मतदाता नं.',
      'मोबाइल नंबर',
      'आधार नंबर',
      'मतदाता पहचान पत्र है',
    ]);
    expect(sheet.rows.last.map((c) => c!.value.toString()), [
      ...v.fields.values,
      'हाँ',
    ]);
  });

  testWidgets('colony search scopes Galis, totals, prefill and house groups', (
    t,
  ) async {
    final store = MemoryStore()
      ..rows.addAll([
        sample('Kavita', '10', '1'),
        sample('Raman', '10', '2', colony: 'shanti  nagar', gali: '३'),
        sample('Vijay', '10', '3', gali: '13'),
        sample('Arun', '10', '4', colony: 'Raj Nagar', gali: '2'),
      ]);
    await open(t, store);
    await t.tap(find.text('All colonies'));
    await t.pumpAndSettle();
    final query = find.byKey(const ValueKey('searchArea'));
    await t.enterText(query, 'SHAnti');
    await t.pumpAndSettle();
    expect(find.text('Raj Nagar'), findsNothing);
    await t.tap(find.text('Shanti Nagar'));
    await t.pumpAndSettle();
    expect(find.text('3 of 4'), findsOneWidget);
    await t.tap(find.text('All Galis'));
    await t.pumpAndSettle();
    expect(find.text('Gali 2'), findsNothing);
    await t.enterText(query, '३');
    await t.pumpAndSettle();
    await t.tap(find.text('Gali 3'));
    await t.pumpAndSettle();
    expect(find.text('2 of 4'), findsOneWidget);
    expect(find.text('2 voters'), findsOneWidget);
    expect(find.text('1 house'), findsOneWidget);
    expect(find.text('House 10  ·  Gali 3  ·  Shanti Nagar'), findsWidgets);
    await t.tap(find.text('Excel'));
    await t.pumpAndSettle();
    expect(find.text('Matching voters (2)'), findsOneWidget);
    expect(find.text('All voters (4)'), findsOneWidget);
    await t.tapAt(const Offset(8, 8));
    await t.pumpAndSettle();
    await t.tap(find.text('Add voter'));
    await t.pumpAndSettle();
    expect(find.text('Shanti Nagar'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.ensureVisible(find.byTooltip('Clear area'));
    await t.tap(find.byTooltip('Clear area'));
    await t.pumpAndSettle();
    expect(find.text('4 of 4'), findsOneWidget);
  });

  testWidgets('switch to Hindi while keeping filters, then edit in Hindi', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = MemoryStore()
      ..rows.add(sample('कविता', '2', '001', colony: 'शांति नगर'));
    bool hindi = false;
    await t.pumpWidget(
      StatefulBuilder(
        builder: (context, update) => LanguageChoice(
          toggle: () => update(() => hindi = !hindi),
          child: MaterialApp(
            theme: registerTheme(),
            supportedLocales: const [Locale('en'), Locale('hi')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            locale: Locale(hindi ? 'hi' : 'en'),
            home: RegisterPage(store: store, signOut: () async {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('All colonies'));
    await t.pumpAndSettle();
    await t.tap(find.text('शांति नगर'));
    await t.pumpAndSettle();
    await t.tap(find.text('हिन्दी'));
    await t.pumpAndSettle();
    expect(find.text('वार्ड 55 मतदाता गणना'), findsOneWidget);
    expect(find.text('शांति नगर'), findsOneWidget);
    expect(find.text('सभी गलियाँ'), findsOneWidget);
    expect(find.text('चुने हुए मतदाता'), findsOneWidget);
    expect(
      DefaultTextStyle.of(t.element(find.text('मतदाता जोड़ें')))
          .style
          .fontFamilyFallback,
      contains('NotoDevanagari'),
    );
    await t.ensureVisible(find.text('कविता'));
    await t.pumpAndSettle();
    await t.tap(find.text('कविता'));
    await t.pumpAndSettle();
    expect(find.text('बदलाव सहेजें'), findsOneWidget);
    expect(find.text('पिता/पति का नाम'), findsOneWidget);
  });
}
