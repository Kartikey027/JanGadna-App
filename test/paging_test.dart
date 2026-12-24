import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jangadna/backend.dart';
import 'package:jangadna/voter.dart';

void main() {
  test(
    'read more than 1,000 records exactly once across Data API pages',
    () async {
      final data = List.generate(
        1013,
        (i) => <String, dynamic>{
          'id': i.toString().padLeft(4, '0'),
          'created_at': '2026-01-01T12:00:00Z',
          for (final field in Field.values) field.key: i.toString(),
        },
      );
      final cursors = <String?>[];
      final client = SupabaseClient(
        'https://example.invalid',
        'test',
        httpClient: MockClient((request) async {
          final p = request.url.queryParameters;
          final List<Map<String, dynamic>> result;
          if (request.url.path.endsWith('register_members')) {
            result = [
              {'email': 'approved@example.invalid'},
            ];
          } else {
            expect(p['order'], startsWith('id.asc'));
            final cursor = p['id'];
            cursors.add(cursor);
            final start = cursor == null
                ? 0
                : int.parse(cursor.substring(3)) + 1;
            result = data.skip(start).take(int.parse(p['limit']!)).toList();
          }
          return http.Response(
            jsonEncode(result),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final rows = await CloudRegister(client).load();
      expect(cursors, [null, 'gt.0499', 'gt.0999', 'gt.1012']);
      expect(rows.map((v) => v.id), data.map((v) => v['id']));
    },
  );
}
