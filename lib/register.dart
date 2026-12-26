import 'dart:async';

import 'offline.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'area.dart';
import 'language.dart';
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
  Timer? retry;
  OfflineRegister? get local =>
      widget.store is OfflineRegister ? widget.store as OfflineRegister : null;
  bool withId = true;
  List<Voter> get section => all.where((v) => v.hasId == withId).toList();
  final search = TextEditingController();
  final scroll = ScrollController();
  final all = <Voter>[];
  late final AppLifecycleListener lifecycle;
  GroupBy group = GroupBy.newest;
  bool loading = false, ready = false, exporting = false, editing = false;
  Area area = const Area();
  (String, String)? error;
  List<Voter> get matches =>
      section.where((v) => area.includes(v) && v.matches(search.text)).toList();
  void order(GroupBy by) {
    group = by;
    all.sort(group.compare);
  }

  void changeArea(Area next) {
    setState(() {
      search.clear();
      area = next;
      order(
        !area.active
            ? GroupBy.newest
            : area.gali == null
            ? GroupBy.gali
            : GroupBy.house,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    retry = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!exporting &&
          (local?.offline == true ||
              local?.pending == true && local?.blocked == false)) {
        refresh();
      }
    });
    lifecycle = AppLifecycleListener(
      onResume: () {
        if (!editing && !exporting) refresh();
      },
    );
    refresh();
  }

  @override
  void dispose() {
    retry?.cancel();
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
      error = (
        'Sign out and use an approved email.',
        'लॉग आउट करें और स्वीकृत ईमेल का उपयोग करें।',
      );
    } catch (_) {
      error = ready
          ? (
              'Refresh failed. Showing the last loaded entries.',
              'रीफ़्रेश नहीं हुआ। पिछली सूची दिखाई जा रही है।',
            )
          : (
              'Could not load the register. Check your connection.',
              'सूची नहीं खुली। इंटरनेट कनेक्शन जाँचें।',
            );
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
          hasId: withId,
          colony: area.colony,
          gali: area.gali,
          store: widget.store,
          onChange: (id, saved) {
            if (!mounted) return;
            setState(() {
              all.removeWhere((v) => v.id == id);
              if (saved != null) {
                all.add(saved);
                withId = saved.hasId;
              }
              if (voter == null) {
                search.clear();
                if (!area.active) group = GroupBy.newest;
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
    final t = context.words;
    final filtered = matches.length != all.length;
    bool? onlyMatches = false;
    if (filtered) {
      onlyMatches = await showDialog<bool>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(t('Excel download', 'एक्सेल डाउनलोड')),
          children: [
            SimpleDialogOption(
              onPressed: matches.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(
                t(
                  'Matching voters (${matches.length})',
                  'चुने हुए मतदाता (${matches.length})',
                ),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                t('All voters (${all.length})', 'सभी मतदाता (${all.length})'),
              ),
            ),
          ],
        ),
      );
    }
    if (onlyMatches == null || !mounted) return;
    setState(() => exporting = true);
    try {
      await refresh();
      if (!mounted || error != null) return;
      final rows = onlyMatches ? matches : List<Voter>.of(all);
      if (rows.isEmpty) {
        notify(t('Nothing to export', 'डाउनलोड के लिए कोई रिकॉर्ड नहीं है'));
        return;
      }
      final bytes = await compute(exportWorkbook, (rows, t.hindi));
      if (!mounted) return;
      final day = indiaDay(DateTime.now()).toIso8601String().split('T').first;
      final file = await FilePicker.saveFile(
        fileName:
            'Ward-55-Vote-Counter-${onlyMatches ? "filtered-" : ""}$day.xlsx',
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted && (file != null || kIsWeb)) {
        notify(
          kIsWeb
              ? t('Excel download started', 'एक्सेल डाउनलोड शुरू हुआ')
              : t('Excel file saved', 'एक्सेल फ़ाइल सहेजी गई'),
        );
      }
    } catch (_) {
      if (mounted) {
        notify(
          t(
            'Could not save the Excel file. Please try again.',
            'एक्सेल फ़ाइल नहीं सहेज सके। फिर कोशिश करें।',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Widget toolbar(Words t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 7, 3, 7),
    child: Row(
      children: [
        const Expanded(child: Brand()),
        const LanguageButton(),
        IconButton(
          tooltip: t('Refresh', 'रीफ़्रेश करें'),
          onPressed: loading ? null : refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
        PopupMenuButton<String>(
          tooltip: t('Account', 'खाता'),
          onSelected: (_) async {
            try {
              if (loading || exporting || local?.pending == true) {
                notify(
                  t(
                    'Sync changes before signing out',
                    'लॉग आउट से पहले बदलाव सिंक करें',
                  ),
                );
                return;
              }
              await local?.forget();
              await widget.signOut();
            } catch (_) {
              if (mounted) {
                notify(
                  t(
                    'Could not sign out. Please try again.',
                    'लॉग आउट नहीं हुआ। फिर कोशिश करें।',
                  ),
                );
              }
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'logout',
              child: Text(t('Sign out', 'लॉग आउट करें')),
            ),
          ],
        ),
      ],
    ),
  );

  Widget filters(Words t, List<Voter> rows) {
    final today = indiaDay(DateTime.now());
    final count = rows.where((v) => indiaDay(v.createdAt!) == today).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final value in [true, false])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    showCheckmark: false,
                    selected: withId == value,
                    selectedColor: mist,
                    label: Text(
                      '${value ? t("With voter ID", "वोटर आईडी है") : t("Without voter ID", "वोटर आईडी नहीं")} (${all.where((v) => v.hasId == value).length})',
                      textAlign: TextAlign.center,
                    ),
                    onSelected: (_) => setState(() {
                      withId = value;
                      search.clear();
                      area = const Area();
                      order(GroupBy.newest);
                    }),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _Summary(
          withId: withId,
          total: rows.length,
          today: count,
          houses: rows.map((v) => v.address).toSet().length,
          filtered: area.active || search.text.trim().isNotEmpty,
        ),
        const SizedBox(height: 14),
        AreaFilters(area: area, rows: section, onChanged: changeArea),
        const SizedBox(height: 10),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: t(
              'Search name, address or no.',
              'नाम, पता या नंबर खोजें',
            ),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: t('Clear search', 'खोज हटाएँ'),
                    onPressed: () => setState(search.clear),
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                t('Voter list', 'मतदाता सूची'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  letterSpacing: -.4,
                ),
              ),
            ),
            Text(
              t(
                '${rows.length} of ${section.length}',
                '${section.length} में से ${rows.length}',
              ),
              style: const TextStyle(color: muted, fontWeight: FontWeight.w600),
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
                        color: group == choice ? pine : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () => setState(() => order(choice)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Text(
                              t.group(choice),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: group == choice ? Colors.white : muted,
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

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final rows = matches;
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
                toolbar(t),
                if (local?.offline == true || local?.pending == true)
                  Container(
                    width: double.infinity,
                    color: apricot,
                    padding: const EdgeInsets.all(7),
                    child: Text(
                      local?.blocked == true
                          ? t(
                              'Sync conflict. Edit or remove the marked entry.',
                              'सिंक में समस्या। चिह्नित रिकॉर्ड बदलें या हटाएँ।',
                            )
                          : local?.pending == true
                          ? t(
                              'Saved on device • Waiting to sync',
                              'फ़ोन पर सहेजा • सिंक बाकी है',
                            )
                          : t(
                              'Offline • Saved list',
                              'ऑफ़लाइन • सहेजी गई सूची',
                            ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                if (loading) const LinearProgressIndicator(minHeight: 2),
                if (error case final e?)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(child: Text(t(e.$1, e.$2))),
                        TextButton(
                          onPressed: refresh,
                          child: Text(t('Retry', 'फिर कोशिश करें')),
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
                          if (i == 0) return filters(t, rows);
                          if (rows.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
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
                                        ? t(
                                            'No voters yet',
                                            'अभी कोई मतदाता नहीं है',
                                          )
                                        : t(
                                            'No matching voters',
                                            'कोई मतदाता नहीं मिला',
                                          ),
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    all.isEmpty
                                        ? t(
                                            'Tap Add voter to start your count.',
                                            'गिनती शुरू करने के लिए मतदाता जोड़ें।',
                                          )
                                        : t(
                                            'Try another name or number.',
                                            'दूसरा नाम या नंबर खोजें।',
                                          ),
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
                                          t.heading(group, v),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        t.voters(counts[key]!),
                                        style: const TextStyle(color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                              _Record(
                                voter: v,
                                pending: local?.queued(v.id!) ?? false,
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
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed: canUse && all.isNotEmpty ? export : null,
                            icon: const Icon(Icons.file_download_outlined),
                            label: Text(
                              exporting
                                  ? t('Saving…', 'सहेज रहे हैं…')
                                  : t('Excel', 'एक्सेल'),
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
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: canUse ? () => edit() : null,
                            icon: const Icon(Icons.add_rounded),
                            label: Text(t('Add voter', 'मतदाता जोड़ें')),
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
    required this.withId,
    required this.filtered,
    required this.total,
    required this.today,
    required this.houses,
  });
  final int total, today, houses;
  final bool filtered, withId;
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
            Text(
              filtered
                  ? context.words('Matching voters', 'चुने हुए मतदाता')
                  : withId
                  ? context.words('Total voters', 'कुल मतदाता')
                  : context.words('Without voter ID', 'बिना वोटर आईडी'),
              style: const TextStyle(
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
              context.words.houses(houses),
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Text(
              context.words('+$today added today', 'आज $today जोड़े गए'),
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
  final bool pending;
  const _Record({
    required this.pending,
    required this.voter,
    required this.onTap,
  });
  final Voter voter;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final v = voter;
    final t = context.words;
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
                            '${t("Father / husband", "पिता/पति")}: ${v[Field.father]}',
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
                  t.address(v),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),
                if (pending)
                  Text(
                    t('Pending sync', 'सिंक बाकी है'),
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                Text(
                  '${t.field(Field.mobile)}: ${v[Field.mobile].isEmpty ? "—" : v[Field.mobile]}',
                ),
                Text(
                  !v.hasId
                      ? '${t.field(Field.aadhaar)}: ${v.masked}'
                      : '${t("Bhaag", "भाग")} ${v[Field.bhaag]}     ${t.field(Field.voter)} ${v[Field.voter]}',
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
