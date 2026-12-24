import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'art.dart';
import 'backend.dart';
import 'voter.dart';

class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.store,
    this.existing,
    required this.onChange,
  });
  final RegisterStore store;
  final Voter? existing;
  final void Function(String id, Voter? saved) onChange;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  final first = FocusNode();
  late final inputs = {
    for (final f in Field.values)
      f: TextEditingController(text: widget.existing?[f]),
  };
  bool busy = false;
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
          Voter(widget.existing?.id, inputs.map((f, c) => MapEntry(f, c.text))),
        );
        widget.onChange(saved.id!, saved);
      }
      if (!mounted) return;
      if (!another) {
        Navigator.pop(
          context,
          remove
              ? 'Voter removed'
              : editing
              ? 'Changes saved'
              : 'Voter added',
        );
      } else {
        for (final f in [Field.name, Field.father, Field.voter]) {
          inputs[f]!.clear();
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Saved. Enter the next voter at this address.'),
            ),
          );
        first.requestFocus();
      }
    } on PostgrestException catch (e) {
      message = e.code == '23505'
          ? 'This voter number already exists in this Bhaag. Check both numbers.'
          : 'Could not save. Refresh the register and check your access.';
    } catch (_) {
      message =
          'Could not confirm the change. Check your connection and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove voter?'),
        content: Text(
          'Remove ${widget.existing![Field.name]} from the shared register? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await save(remove: true);
  }

  Widget input(Field f) => TextFormField(
    key: ValueKey(f),
    controller: inputs[f],
    focusNode: f == Field.name ? first : null,
    textCapitalization: f.limit > 40
        ? TextCapitalization.words
        : TextCapitalization.characters,
    maxLength: f.limit,
    enabled: !busy,
    autocorrect: false,
    textInputAction: f == Field.voter
        ? TextInputAction.done
        : TextInputAction.next,
    decoration: InputDecoration(labelText: f.label, counterText: ''),
    validator: (s) => s == null || s.trim().isEmpty ? 'Required' : null,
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
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit voter' : 'Add voter'),
        actions: [
          if (editing)
            IconButton(
              onPressed: busy ? null : confirmDelete,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove voter',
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
                    const SectionLabel('Personal details'),
                    input(Field.name),
                    const SizedBox(height: 16),
                    input(Field.father),
                    const SizedBox(height: 14),
                    const SectionLabel('Address'),
                    pair(Field.house, Field.gali),
                    const SizedBox(height: 16),
                    input(Field.colony),
                    const SizedBox(height: 14),
                    const SectionLabel('Voter details'),
                    pair(Field.bhaag, Field.voter),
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
                            ? 'Saving…'
                            : editing
                            ? 'Save changes'
                            : 'Save voter',
                      ),
                    ),
                    if (!editing) ...[
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: busy ? null : () => save(another: true),
                        child: const Text(
                          'Save & add at same house',
                          style: TextStyle(fontSize: 16),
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
