import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'backend.dart';
import 'voter.dart';

abstract interface class Snapshot {
  Future<String?> read();
  Future<void> write(String? content);
}

class DeviceSnapshot implements Snapshot {
  DeviceSnapshot(String account)
    : key = 'ward55.${Uri.parse(projectUrl).host}.$account';
  final String key;
  static const storage = FlutterSecureStorage();
  @override
  Future<String?> read() => storage.read(key: key);
  @override
  Future<void> write(String? content) =>
      storage.write(key: key, value: content);
}

/// A single encrypted snapshot commits the list and outbox together.
/// The register UI serializes refresh, form submission and deletion.
class OfflineRegister implements RegisterStore {
  OfflineRegister(this.remote, this.disk);
  final CloudRegister remote;
  final Snapshot disk;
  Map<String, Voter> _rows = {};
  Map<String, String> _queue = {};
  bool offline = false, blocked = false, _authorized = false;
  bool get pending => _queue.isNotEmpty;
  bool queued(String id) => _queue.containsKey(id);

  Future<void> _commit(
    Map<String, Voter> rows,
    Map<String, String> queue,
  ) async {
    await disk.write(
      jsonEncode({
        'rows': [
          for (final v in rows.values)
            {
              ...v.toJson(),
              'id': v.id,
              'created_at': v.createdAt!.toIso8601String(),
            },
        ],
        'queue': queue,
      }),
    );
    _rows = rows;
    _queue = queue;
    _authorized = true;
  }

  Future<void> forget() async {
    _authorized = false;
    _rows = {};
    _queue = {};
    await disk.write(null);
  }

  @override
  Future<List<Voter>> load() async {
    if (!_authorized) {
      final data = await disk.read();
      if (data != null) {
        final cached = jsonDecode(data);
        final rows = (cached['rows'] as List).map((r) => Voter.fromJson(r));
        _rows = {for (final v in rows) v.id!: v};
        _queue = Map<String, String>.from(cached['queue']);
        _authorized = true;
      }
    }
    blocked = false;
    try {
      final cloud = await remote.load().timeout(const Duration(seconds: 12));
      final rows = {for (final v in cloud) v.id!: v};
      final queue = {..._queue};
      for (final item in _queue.entries) {
        final id = item.key;
        final v = _rows[id];
        try {
          if (item.value == 'delete') {
            if (rows.containsKey(id)) {
              await remote.remove(id).timeout(const Duration(seconds: 10));
            }
            rows.remove(id);
          } else {
            // Reuse the device UUID if an earlier insert succeeded but its
            // response was lost. Updates never re-create a remotely deleted row.
            final create = item.value == 'add' && !rows.containsKey(id);
            rows[id] = await (create ? remote.insert(v!) : remote.save(v!))
                .timeout(const Duration(seconds: 10));
          }
          queue.remove(id);
        } on PostgrestException catch (e) {
          if (e.code == '42501') throw const AccessDenied();
          if (e.code != '23505' && e.code != 'PGRST116' && e.code != '23514') {
            rethrow;
          }
          blocked = true;
          if (v != null) rows[id] = v;
        }
      }
      await _commit(rows, queue);
      offline = false;
    } on AccessDenied {
      await forget();
      rethrow;
    } on AuthException {
      rethrow;
    } catch (_) {
      if (!_authorized) rethrow;
      offline = true;
    }
    return _rows.values.toList();
  }

  @override
  Future<Voter> save(Voter v) async {
    if (!_authorized) throw const AccessDenied();
    final id = v.id ?? const Uuid().v4();
    for (final other in _rows.values) {
      if (other.id == id || v.hasId != other.hasId) continue;
      final duplicate = v.hasId
          ? other.normalized(Field.bhaag) == v.normalized(Field.bhaag) &&
                other.normalized(Field.voter) == v.normalized(Field.voter)
          : other[Field.aadhaar] == v[Field.aadhaar];
      if (duplicate) {
        throw const PostgrestException(message: 'Duplicate', code: '23505');
      }
    }
    final row = Voter(
      id,
      v.fields,
      createdAt: _rows[id]?.createdAt ?? DateTime.now().toUtc(),
    );
    await _commit(
      {..._rows, id: row},
      {..._queue, id: _queue[id] ?? (v.id == null ? 'add' : 'edit')},
    );
    return row;
  }

  @override
  Future<void> remove(String id) async {
    if (!_authorized) throw const AccessDenied();
    await _commit({..._rows}..remove(id), {..._queue, id: 'delete'});
  }
}
