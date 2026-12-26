import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voter.dart';

class Words {
  const Words(this.hindi);
  final bool hindi;
  String call(String english, String translation) =>
      hindi ? translation : english;
  String get title => this('Ward 55 Vote Counter', 'वार्ड 55 मतदाता गणना');
  String voters(int count) =>
      this('$count ${count == 1 ? "voter" : "voters"}', '$count मतदाता');
  String houses(int count) =>
      this('$count ${count == 1 ? "house" : "houses"}', '$count मकान');
  String field(Field f) => this(f.label, switch (f) {
    Field.name => 'नाम',
    Field.father => 'पिता/पति का नाम',
    Field.house => 'मकान नं.',
    Field.gali => 'गली नं.',
    Field.colony => 'कॉलोनी का नाम',
    Field.bhaag => 'भाग नं.',
    Field.voter => 'मतदाता नं.',
    Field.mobile => 'मोबाइल नंबर',
    Field.aadhaar => 'आधार नंबर',
  });
  String group(GroupBy g) => this(g.label, switch (g) {
    GroupBy.newest => 'नए',
    GroupBy.house => 'मकान',
    GroupBy.gali => 'गली',
    GroupBy.colony => 'कॉलोनी',
  });
  String address(Voter v) =>
      '${group(GroupBy.house)} ${v[Field.house]}  ·  ${group(GroupBy.gali)} ${v[Field.gali]}  ·  ${v[Field.colony]}';
  String heading(GroupBy g, Voter v) => switch (g) {
    GroupBy.newest => dayLabel(indiaDay(v.createdAt!), hindi: hindi),
    GroupBy.house => address(v),
    GroupBy.gali => '${group(g)} ${v[Field.gali]}  ·  ${v[Field.colony]}',
    GroupBy.colony => v[Field.colony],
  };
}

extension LocalWords on BuildContext {
  Words get words => Words(Localizations.localeOf(this).languageCode == 'hi');
}

class LanguageChoice extends InheritedWidget {
  const LanguageChoice({required this.toggle, required super.child, super.key});
  final VoidCallback toggle;
  static const preference = 'ward55.hindi';
  static Future<bool> read() async {
    try {
      return await SharedPreferencesAsync().getBool(preference) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> save(bool hindi) async {
    try {
      await SharedPreferencesAsync().setBool(preference, hindi);
    } catch (_) {
      /* Private browsing may disable storage. Keep the in-memory choice. */
    }
  }

  @override
  bool updateShouldNotify(LanguageChoice oldWidget) =>
      oldWidget.toggle != toggle;
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context) {
    final choice = context.dependOnInheritedWidgetOfExactType<LanguageChoice>();
    final t = context.words;
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      onPressed: choice?.toggle,
      child: Text(
        t('हिन्दी', 'English'),
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    );
  }
}
