import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'art.dart';
import 'backend.dart';
import 'language.dart';
import 'voter.dart';

class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.store,
    this.existing,
    this.hasId = true,
    this.colony,
    this.gali,
    required this.onChange,
  });
  final RegisterStore store;
  final Voter? existing;
  final bool hasId;
  final String? colony, gali;
  final void Function(String id, Voter? saved) onChange;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  final first = FocusNode();
  late final inputs = {
    for (final f in Field.values)
      f: TextEditingController(
        text:
            widget.existing?[f] ??
            switch (f) {
              Field.colony => widget.colony,
              Field.gali => widget.gali,
              _ => null,
            },
      ),
  };
  late bool hasId = widget.existing?.hasId ?? widget.hasId;
  bool busy = false, showNumber = false;
  String? message;
  bool get editing => widget.existing != null;

  @override
  void dispose() {
    first.dispose();
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save({bool another = false, bool remove = false}) async {
    if (busy || (!remove && !form.currentState!.validate())) return;
    final t = context.words;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (remove) {
        final id = widget.existing!.id!;
        await widget.store.remove(id);
        widget.onChange(id, null);
      } else {
        final saved = await widget.store.save(
          Voter(widget.existing?.id, {
            for (final f in Field.values)
              if (visible(f))
                f: switch (f) {
                  Field.mobile ||
                  Field.aadhaar ||
                  Field.bhaag ||
                  Field.voter => digits(inputs[f]!.text),
                  _ => inputs[f]!.text,
                },
          }),
        );
        widget.onChange(saved.id!, saved);
      }
      if (!mounted) return;
      if (!another) {
        Navigator.pop(
          context,
          remove
              ? t('Voter removed', 'मतदाता हटा दिया गया')
              : editing
              ? t('Changes saved', 'बदलाव सहेजे गए')
              : t('Voter added', 'मतदाता जोड़ा गया'),
        );
      } else {
        for (final f in [
          Field.name,
          Field.father,
          Field.voter,
          Field.mobile,
          Field.aadhaar,
        ]) {
          inputs[f]!.clear();
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                t(
                  'Saved. Enter the next voter at this address.',
                  'सहेज लिया। इसी मकान के अगले मतदाता का विवरण भरें।',
                ),
              ),
            ),
          );
        first.requestFocus();
      }
    } on PostgrestException catch (e) {
      message = e.code == '23505'
          ? t(
              'This voter or Aadhaar number is already listed.',
              'यह मतदाता या आधार नंबर पहले से सूची में है।',
            )
          : t(
              'Could not save. Refresh the register and check your access.',
              'सहेज नहीं सके। सूची रीफ़्रेश करें और अपनी अनुमति जाँचें।',
            );
    } catch (_) {
      message = t(
        'Could not confirm the change. Check your connection and try again.',
        'बदलाव की पुष्टि नहीं हुई। इंटरनेट जाँचकर फिर कोशिश करें।',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmDelete() async {
    final t = context.words;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Remove voter?', 'मतदाता हटाएँ?')),
        content: Text(
          t(
            'Remove ${widget.existing![Field.name]} from the shared register? This cannot be undone.',
            'क्या साझा सूची से ${widget.existing![Field.name]} को हटा दें? यह बदलाव वापस नहीं लिया जा सकेगा।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Cancel', 'रद्द करें')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              t('Remove', 'हटाएँ'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await save(remove: true);
  }

  String digits(String value) => value.trim().replaceAllMapped(
    RegExp('[०-९]'),
    (m) => (m[0]!.codeUnitAt(0) - 0x966).toString(),
  );
  bool visible(Field f) => switch (f) {
    Field.voter || Field.bhaag => hasId,
    Field.aadhaar => !hasId,
    _ => true,
  };
  Widget input(Field f) => TextFormField(
    key: ValueKey(f),
    controller: inputs[f],
    keyboardType: f == Field.mobile || f == Field.aadhaar
        ? TextInputType.number
        : null,
    enableSuggestions: false,
    obscureText: f == Field.aadhaar && !showNumber,

    focusNode: f == Field.name ? first : null,
    textCapitalization: f.limit > 40
        ? TextCapitalization.words
        : TextCapitalization.characters,
    maxLength: f.limit,
    enabled: !busy,
    autocorrect: false,
    textInputAction: f == Field.voter || f == Field.aadhaar
        ? TextInputAction.done
        : TextInputAction.next,
    decoration: InputDecoration(
      labelText: context.words.field(f),
      counterText: '',
      suffixIcon: f == Field.aadhaar
          ? IconButton(
              tooltip: context.words(
                'Show or hide Aadhaar',
                'आधार दिखाएँ या छिपाएँ',
              ),
              onPressed: () => setState(() => showNumber = !showNumber),
              icon: Icon(showNumber ? Icons.visibility_off : Icons.visibility),
            )
          : null,
    ),
    validator: (value) {
      final t = context.words;
      final number = digits(value ?? '');
      if (number.isEmpty) return t('Required', 'ज़रूरी है');
      if (f == Field.mobile && !RegExp(r'^[0-9]{10}$').hasMatch(number)) {
        return t('Enter 10 digits', '10 अंक लिखें');
      }
      if (f == Field.aadhaar && !RegExp(r'^[2-9][0-9]{11}$').hasMatch(number)) {
        return t(
          'Enter a 12-digit Aadhaar number',
          '12 अंकों का आधार नंबर लिखें',
        );
      }
      return null;
    },
  );

  Widget pair(Field a, Field b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: input(a)),
      const SizedBox(width: 12),
      Expanded(child: input(b)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            editing
                ? t('Edit voter', 'विवरण बदलें')
                : t('Add voter', 'मतदाता जोड़ें'),
          ),
          actions: [
            if (editing)
              IconButton(
                onPressed: busy ? null : confirmDelete,
                icon: const Icon(Icons.delete_outline),
                tooltip: t('Remove voter', 'मतदाता हटाएँ'),
              ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionLabel(t('Personal details', 'व्यक्तिगत जानकारी')),
                      input(Field.name),
                      const SizedBox(height: 16),
                      input(Field.father),
                      const SizedBox(height: 16),
                      input(Field.mobile),
                      const SizedBox(height: 14),
                      SectionLabel(t('Address', 'पता')),
                      pair(Field.house, Field.gali),
                      const SizedBox(height: 16),
                      input(Field.colony),
                      const SizedBox(height: 14),
                      SectionLabel(t('Voter details', 'मतदाता की जानकारी')),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('Has voter ID', 'मतदाता पहचान पत्र है')),
                        value: hasId,
                        onChanged: busy
                            ? null
                            : (v) => setState(() {
                                hasId = v;
                                showNumber = false;
                              }),
                      ),
                      const SizedBox(height: 8),
                      if (hasId)
                        pair(Field.bhaag, Field.voter)
                      else
                        input(Field.aadhaar),
                      if (message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            message!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: busy ? null : () => save(),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          busy
                              ? t('Saving…', 'सहेज रहे हैं…')
                              : editing
                              ? t('Save changes', 'बदलाव सहेजें')
                              : t('Save voter', 'मतदाता सहेजें'),
                        ),
                      ),
                      if (!editing) ...[
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: busy ? null : () => save(another: true),
                          child: Text(
                            t(
                              'Save & add at same house',
                              'सहेजें और इसी मकान में अगला जोड़ें',
                            ),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 12),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        color: pine,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
