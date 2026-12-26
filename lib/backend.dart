import 'package:supabase_flutter/supabase_flutter.dart';

import 'voter.dart';

const projectUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://njwgqytnitmawoyzctrz.supabase.co',
);

// Public client configuration. Access is restricted by Postgres RLS.
Future<void> connect() async {
  await Supabase.initialize(
    url: projectUrl,
    publishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_KL3Y0872J7bFukhRXWcyFA_5Z-ivX6e',
    ),
  );
}

abstract interface class RegisterStore {
  Future<List<Voter>> load();
  Future<Voter> save(Voter voter);
  Future<void> remove(String id);
}

class CloudRegister implements RegisterStore {
  CloudRegister(this.client);
  final SupabaseClient client;

  @override
  Future<List<Voter>> load() async {
    final member = await client
        .from("register_members")
        .select("email")
        .maybeSingle();
    if (member == null) throw const AccessDenied();
    // Keyset paging avoids the Data API row cap and shifting offsets on deletion.
    final all = <Voter>[];
    while (true) {
      var query = client.from('voters').select();
      if (all.isNotEmpty) query = query.gt('id', all.last.id!);
      final page = await query.order('id', ascending: true).limit(500);
      if (page.isEmpty) return all;
      all.addAll(page.map(Voter.fromJson));
    }
  }

  Future<Voter> insert(Voter v) async => Voter.fromJson(
    await client
        .from("voters")
        .insert({"id": v.id, ...v.toJson()})
        .select()
        .single(),
  );

  @override
  Future<Voter> save(Voter voter) async {
    final table = client.from('voters');
    final operation = voter.id == null
        ? table.insert(voter.toJson())
        : table.update(voter.toJson()).eq('id', voter.id!);
    return Voter.fromJson(await operation.select().single());
  }

  @override
  Future<void> remove(String id) async {
    await client.from('voters').delete().eq('id', id).select('id').single();
  }
}

class AccessDenied implements Exception {
  const AccessDenied();
}
