import 'package:flutter_test/flutter_test.dart';
import 'package:jangadna/backend.dart';
import 'package:jangadna/offline.dart';
import 'package:jangadna/voter.dart';
import 'package:jangadna/export.dart';
import 'package:excel/excel.dart' show Excel;
import 'package:supabase_flutter/supabase_flutter.dart' hide Snapshot;

class Disk implements Snapshot {
  String? data;
  @override
  Future<String?> read() async => data;
  @override
  Future<void> write(String? value) async {
    data = value;
  }
}

class Remote implements CloudRegister {
  @override
  SupabaseClient get client => throw UnimplementedError();
  final rows = <String, Voter>{};
  bool online = true, lost = false, denied = false;
  @override
  Future<List<Voter>> load() async {
    if (denied) throw const AccessDenied();
    if (!online) throw Exception('offline');
    return rows.values.toList();
  }

  @override
  Future<Voter> insert(Voter v) async {
    expect(rows.containsKey(v.id), isFalse);
    rows[v.id!] = v;
    if (lost) throw Exception('lost response');
    return v;
  }

  @override
  Future<Voter> save(Voter v) async => rows[v.id!] = v;
  @override
  Future<void> remove(String id) async {
    rows.remove(id);
  }
}

void main() {
  final entry = Voter(null, {
    Field.name: 'Sample',
    Field.father: 'Relative',
    Field.aadhaar: '222222222222',
    Field.mobile: '9000000000',
    Field.house: 'A',
    Field.gali: '1',
    Field.colony: 'Sample',
  });
  test('offline restart, lost acknowledgement, edit and delete', () async {
    final disk = Disk(), remote = Remote();
    var store = OfflineRegister(remote, disk);
    await store.load();
    remote.online = false;
    final saved = await store.save(entry);
    store = OfflineRegister(remote, disk);
    expect((await store.load()).single.id, saved.id);
    expect(store.pending, true);
    await expectLater(store.save(entry), throwsA(isA<PostgrestException>()));
    remote.online = true;
    remote.lost = true;
    await store.load();
    expect(store.pending, true);
    await store.load();
    expect(store.pending, false);
    expect(remote.rows.length, 1);
    await store.save(Voter(saved.id, {...entry.fields, Field.name: 'Edited'}));
    await store.load();
    expect(remote.rows.values.single[Field.name], 'Edited');
    remote.online = false;
    await store.remove(saved.id!);
    expect(await store.load(), isEmpty);
    remote.online = true;
    await store.load();
    expect(remote.rows, isEmpty);
    remote.denied = true;
    await expectLater(store.load(), throwsA(isA<AccessDenied>()));
    expect(disk.data, isNull);
  });
  test('without ID omits roll fields and masks Aadhaar in Excel', () {
    expect(entry.hasId, false);
    expect(entry.toJson()['bhaag_no'], isNull);
    expect(entry.toJson()['voter_no'], isNull);
    final row = Excel.decodeBytes(workbook([entry]))['Voters'].rows.last;
    expect(row[8]!.value.toString(), 'XXXX XXXX 2222');
    expect(row[9]!.value.toString(), 'No');
  });
}
