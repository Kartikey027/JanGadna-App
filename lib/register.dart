import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'backend.dart';
import 'editor.dart';
import 'export.dart';
import 'voter.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.store, required this.signOut});
  final RegisterStore store;
  final Future<void> Function() signOut;
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final search = TextEditingController();
  final scroll = ScrollController();
  final all = <Voter>[];
  late final AppLifecycleListener lifecycle;
  GroupBy group = GroupBy.newest;
  bool loading = false, ready = false, exporting = false, editing = false;
  String? error;

  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(
      onResume: () {
        if (!editing && !exporting) refresh();
      },
    );
    refresh();
  }

  @override
  void dispose() {
    lifecycle.dispose();
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    if (loading || editing) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.store.load();
      if (!mounted) return;
      all
        ..clear()
        ..addAll(result)
        ..sort(group.compare);
      ready = true;
    } on AccessDenied {
      all.clear();
      ready = false;
      error =
          'This email is not on the register’s access list. Sign out and use an approved email.';
    } catch (_) {
      error = ready
          ? 'Refresh failed. Showing the last loaded entries.'
          : 'Could not load the register. Check your connection.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void notify(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> edit([Voter? voter]) async {
    if (editing || loading) return;
    editing = true;
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Editor(
          existing: voter,
          store: widget.store,
          onChange: (id, saved) {
            if (!mounted) return;
            setState(() {
              all.removeWhere((v) => v.id == id);
              if (saved != null) all.add(saved);
              if (voter == null) {
                search.clear();
                group = GroupBy.newest;
              }
              all.sort(group.compare);
            });
          },
        ),
      ),
    );
    editing = false;
    if (!mounted) return;
    if (message != null) notify(message);
    if (voter == null && scroll.hasClients) scroll.jumpTo(0);
    await refresh();
  }

  Future<void> export() async {
    setState(() => exporting = true);
    try {
      // Fetch again so another device's most recent entries are included.
      await refresh();
      if (!mounted || error != null || all.isEmpty) return;
      final bytes = await compute(workbook, List<Voter>.of(all));
      if (!mounted) return;
      final day = indiaDay(DateTime.now()).toIso8601String().split('T').first;
      final file = await FilePicker.saveFile(
        fileName: 'JanGadna-$day.xlsx',
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted && (file != null || kIsWeb)) {
        notify(kIsWeb ? 'Excel download started' : 'Excel file saved');
      }
    } catch (_) {
      if (mounted) notify('Could not save the Excel file. Please try again.');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = indiaDay(DateTime.now());
    final count = all.where((v) => indiaDay(v.createdAt!) == today).length;
    final rows = search.text.trim().isEmpty
        ? all
        : all.where((v) => v.matches(search.text)).toList();
    final counts = <Object, int>{};
    for (final v in rows) {
      counts.update(group.keyOf(v), (n) => n + 1, ifAbsent: () => 1);
    }
    final canUse = ready && !loading && !exporting;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 6, 8),
                  child: Row(
                    children: [
                      const Expanded(child: Brand()),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: loading ? null : refresh,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Account',
                        onSelected: (_) async {
                          try {
                            await widget.signOut();
                          } catch (_) {
                            if (mounted) {
                              notify('Could not sign out. Please try again.');
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'logout',
                            child: Text('Sign out'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (loading) const LinearProgressIndicator(minHeight: 2),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(child: Text(error!)),
                        TextButton(
                          onPressed: refresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                if (ready) ...[
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: refresh,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        controller: scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: rows.isEmpty ? 2 : rows.length + 1,
                        itemBuilder: (context, i) {
                          if (i == 0) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _Summary(
                                  total: all.length,
                                  today: count,
                                  houses: all
                                      .map((v) => v.address)
                                      .toSet()
                                      .length,
                                ),
                                const SizedBox(height: 16),
                                TextField(
                                  controller: search,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    hintText: 'Search name, address or no.',
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                    ),
                                    suffixIcon: search.text.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Clear search',
                                            onPressed: () =>
                                                setState(search.clear),
                                            icon: const Icon(Icons.close),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Voter list',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 21,
                                          letterSpacing: -.5,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${rows.length} of ${all.length}',
                                      style: const TextStyle(
                                        color: muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xffe5ebe7),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Row(
                                      children: [
                                        for (final choice in GroupBy.values)
                                          Expanded(
                                            child: Semantics(
                                              selected: group == choice,
                                              button: true,
                                              child: Material(
                                                color: group == choice
                                                    ? pine
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  onTap: () => setState(() {
                                                    group = choice;
                                                    all.sort(group.compare);
                                                  }),
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 12,
                                                        ),
                                                    child: Text(
                                                      choice.label,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: group == choice
                                                            ? Colors.white
                                                            : muted,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          if (rows.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 42),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.people_outline_rounded,
                                    color: muted,
                                    size: 42,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    all.isEmpty
                                        ? 'No voters yet'
                                        : 'No matching voters',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    all.isEmpty
                                        ? 'Tap Add voter to start your count.'
                                        : 'Try another name or number.',
                                    style: const TextStyle(color: muted),
                                  ),
                                ],
                              ),
                            );
                          }
                          final v = rows[i - 1], key = group.keyOf(v);
                          return Column(
                            children: [
                              if (i == 1 || group.keyOf(rows[i - 2]) != key)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    2,
                                    20,
                                    2,
                                    10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          group.heading(v),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${counts[key]} ${counts[key] == 1 ? 'voter' : 'voters'}',
                                        style: const TextStyle(color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                              _Record(
                                voter: v,
                                onTap: canUse ? () => edit(v) : null,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: canUse && all.isNotEmpty ? export : null,
                            icon: const Icon(Icons.file_download_outlined),
                            label: Text(
                              exporting ? 'Saving…' : 'Excel',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: FilledButton.icon(
                            onPressed: canUse ? () => edit() : null,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add voter'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.total,
    required this.today,
    required this.houses,
  });
  final int total, today, houses;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: pine,
      borderRadius: BorderRadius.circular(22),
    ),
    child: CustomPaint(
      painter: const Streetscape(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Total voters',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '$total',
              style: const TextStyle(
                fontSize: 44,
                height: 1.18,
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
              ),
            ),
            Text(
              '$houses ${houses == 1 ? 'house' : 'houses'}',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Text(
              '+$today added today',
              style: const TextStyle(
                color: apricot,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Record extends StatelessWidget {
  const _Record({required this.voter, required this.onTap});
  final Voter voter;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final v = voter;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xffdce5df)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: mist,
                      foregroundColor: pine,
                      child: Text(
                        v[Field.name].characters.first.toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v[Field.name],
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            'Father: ${v[Field.father]}',
                            style: const TextStyle(color: muted, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: muted),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'House ${v[Field.house]}  ·  Gali ${v[Field.gali]}  ·  ${v[Field.colony]}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Bhaag ${v[Field.bhaag]}     Voter no. ${v[Field.voter]}',
                  style: const TextStyle(color: muted, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
