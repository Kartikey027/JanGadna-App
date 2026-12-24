import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'language.dart';
import 'voter.dart';

class Area {
  const Area([this.colony, this.gali]) : assert(gali == null || colony != null);
  final String? colony, gali;

  bool get active => colony != null;

  bool includes(Voter row) =>
      (colony == null || row.normalized(Field.colony) == searchKey(colony!)) &&
      (gali == null || row.normalized(Field.gali) == searchKey(gali!));

  List<AreaOption> options(List<Voter> all, Field field) {
    assert(field == Field.colony || field == Field.gali);
    final options = <String, AreaOption>{};
    final parent = field == Field.colony ? const Area() : Area(colony);
    for (final v in all.where(parent.includes)) {
      final key = v.normalized(field);
      final item = options.putIfAbsent(key, () => AreaOption(v[field]));
      item.voters++;
      item.houses.add(v.address);
    }
    return options.values.toList()
      ..sort((a, b) => compareNatural(searchKey(a.label), searchKey(b.label)));
  }
}

class AreaOption {
  AreaOption(this.label);
  final String label;
  int voters = 0;
  final houses = <(String, String, String)>{};
}

class AreaFilters extends StatelessWidget {
  const AreaFilters({
    super.key,
    required this.area,
    required this.rows,
    required this.onChanged,
  });
  final Area area;
  final List<Voter> rows;
  final ValueChanged<Area> onChanged;

  Future<void> pick(BuildContext context, Field field) async {
    FocusScope.of(context).unfocus();
    final colony = field == Field.colony;
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _Chooser(
        options: area.options(rows, field),
        field: field,
        current: colony ? area.colony : area.gali,
        colony: area.colony,
      ),
    );
    if (selected == null || !context.mounted) return;
    final value = selected.isEmpty ? null : selected;
    onChanged(colony ? Area(value) : Area(area.colony, value));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    Widget button(Field field, String text, bool enabled, bool selected) =>
        Expanded(
          flex: field == Field.colony ? 6 : 5,
          child: OutlinedButton(
            key: ValueKey(field),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: selected ? mist : Colors.white,
              side: BorderSide(
                color: selected ? pine : const Color(0xffd6e1dc),
              ),
            ),
            onPressed: enabled ? () => pick(context, field) : null,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more, size: 20),
              ],
            ),
          ),
        );
    return Row(
      children: [
        button(
          Field.colony,
          area.colony ?? t('All colonies', 'सभी कॉलोनियाँ'),
          true,
          area.active,
        ),
        const SizedBox(width: 8),
        button(
          Field.gali,
          area.gali == null
              ? t('All Galis', 'सभी गलियाँ')
              : '${t("Gali", "गली")} ${area.gali}',
          area.active,
          area.gali != null,
        ),
        if (area.active)
          IconButton(
            tooltip: t('Clear area', 'क्षेत्र हटाएँ'),
            onPressed: () => onChanged(const Area()),
            icon: const Icon(Icons.close_rounded),
          ),
      ],
    );
  }
}

class _Chooser extends StatefulWidget {
  const _Chooser({
    required this.options,
    required this.field,
    required this.current,
    required this.colony,
  });
  final List<AreaOption> options;
  final Field field;
  final String? current, colony;
  @override
  State<_Chooser> createState() => _ChooserState();
}

class _ChooserState extends State<_Chooser> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final colony = widget.field == Field.colony;
    final matches = widget.options
        .where((o) => searchKey(o.label).contains(query))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .9,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                colony
                    ? t('Choose colony', 'कॉलोनी चुनें')
                    : t(
                        'Choose Gali · ${widget.colony}',
                        'गली चुनें · ${widget.colony}',
                      ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: TextField(
                autofocus: true,
                key: const ValueKey('searchArea'),
                onChanged: (s) => setState(() => query = searchKey(s)),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: colony
                      ? t('Search colony name', 'कॉलोनी का नाम खोजें')
                      : t('Search Gali number', 'गली नंबर खोजें'),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: matches.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    if (query.isNotEmpty) {
                      return matches.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(22),
                              child: Text(
                                t('No matches', 'कोई परिणाम नहीं मिला'),
                              ),
                            )
                          : const SizedBox.shrink();
                    }
                    return ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(
                        colony
                            ? t('All colonies', 'सभी कॉलोनियाँ')
                            : t('All Galis', 'सभी गलियाँ'),
                      ),
                      onTap: () => Navigator.pop(context, ''),
                    );
                  }
                  final item = matches[i - 1];
                  final selected =
                      widget.current != null &&
                      searchKey(widget.current!) == searchKey(item.label);
                  return ListTile(
                    title: Text(
                      colony ? item.label : '${t("Gali", "गली")} ${item.label}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${t.houses(item.houses.length)}  ·  ${t.voters(item.voters)}',
                    ),
                    selected: selected,
                    trailing: Icon(
                      selected ? Icons.check : Icons.chevron_right_rounded,
                    ),
                    onTap: () => Navigator.pop(context, item.label),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
