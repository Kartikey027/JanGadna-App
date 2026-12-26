import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'art.dart';
import 'backend.dart';
import 'offline.dart';
import 'register.dart';
import 'language.dart';
import 'confirmation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await connect();
  runApp(WardApp(hindi: await LanguageChoice.read()));
}

ThemeData registerTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: pine)
      .copyWith(primary: pine, surface: Colors.white, onSurface: dark);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xffd6e1dc)),
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamilyFallback: const ['NotoDevanagari'],
    scaffoldBackgroundColor: paper,
    appBarTheme: const AppBarThemeData(
      backgroundColor: paper,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: pine, width: 2),
      ),
      hintStyle: const TextStyle(color: muted),
      prefixIconColor: muted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 54),
        textStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          fontFamilyFallback: ['NotoDevanagari'],
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 54),
        side: const BorderSide(color: pine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class WardApp extends StatefulWidget {
  const WardApp({required this.hindi, super.key});
  final bool hindi;
  @override
  State<WardApp> createState() => _WardAppState();
}

class _WardAppState extends State<WardApp> {
  late bool hindi = widget.hindi;
  final db = Supabase.instance.client;
  OfflineRegister? store;
  String? account;

  void toggle() {
    setState(() => hindi = !hindi);
    LanguageChoice.save(hindi);
  }

  @override
  Widget build(BuildContext context) => LanguageChoice(
    toggle: toggle,
    child: StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      builder: (context, state) {
        final user = db.auth.currentUser;
        if (account != user?.id) {
          account = user?.id;
          store = user == null
              ? null
              : OfflineRegister(CloudRegister(db), DeviceSnapshot(user.id));
        }
        return MaterialApp(
          key: ValueKey(user?.id),
          title: Words(hindi).title,
          locale: Locale(hindi ? 'hi' : 'en'),
          supportedLocales: const [Locale('en'), Locale('hi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: registerTheme(),
          home: user == null
              ? const LoginPage()
              : RegisterPage(
                  store: store!,
                  signOut: () => db.auth.signOut(scope: SignOutScope.local),
                ),
        );
      },
    ),
  );
}

enum _Mode { signIn, setup, verify }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(),
      password = TextEditingController(),
      confirmation = TextEditingController();
  bool busy = false, hidden = true;
  _Mode mode = _Mode.signIn;
  (String, String)? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void change(_Mode value) {
    setState(() {
      mode = value;
      password.clear();
      confirmation.clear();
      hidden = true;
      error = null;
    });
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final address = email.text.trim();
      if (!address.contains('@')) {
        error = ('Enter your email address.', 'अपना ईमेल पता लिखें।');
        return;
      }
      final auth = Supabase.instance.client.auth;
      switch (mode) {
        case _Mode.setup:
          if (password.text.length < 10) {
            error = (
              'Use at least 10 characters for your password.',
              'कम से कम 10 अक्षरों का पासवर्ड रखें।',
            );
            return;
          }
          final result = await auth.signUp(
            email: address,
            password: password.text,
          );
          if (mounted && result.session == null) change(_Mode.verify);
        case _Mode.verify:
          final token = confirmation.text;
          confirmation.clear();
          await confirmSignup(auth, address, token);
        case _Mode.signIn:
          if (password.text.isEmpty) {
            error = ('Enter your password.', 'अपना पासवर्ड लिखें।');
            return;
          }
          await auth.signInWithPassword(
            email: address,
            password: password.text,
          );
      }
    } on FormatException {
      error = (
        'Copy the original confirmation link from your email, or enter the code.',
        'ईमेल से मूल पुष्टि लिंक कॉपी करें या कोड लिखें।',
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'email_not_confirmed') {
        change(_Mode.verify);
        return;
      }
      error = switch (mode) {
        _Mode.signIn => (
          'Check your email and password and try again.',
          'ईमेल और पासवर्ड जाँचकर फिर कोशिश करें।',
        ),
        _Mode.setup => (
          'Could not send confirmation. Ask the project owner to check your account.',
          'पुष्टि ईमेल नहीं भेज सके। व्यवस्थापक से खाता जाँचने को कहें।',
        ),
        _Mode.verify => (
          'Link or code expired or already used. If you opened the link, try signing in.',
          'लिंक या कोड पुराना है या इस्तेमाल हो चुका है। अगर आपने लिंक खोला है तो लॉग इन करें।',
        ),
      };
    } catch (_) {
      error = (
        'Check your connection and try again.',
        'इंटरनेट कनेक्शन जाँचकर फिर कोशिश करें।',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final verifying = mode == _Mode.verify, setup = mode == _Mode.setup;
    final signIn = t('Sign in', 'लॉग इन करें');
    final verify = t('Confirm email', 'ईमेल की पुष्टि करें');
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Expanded(child: Brand()),
                      LanguageButton(),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      color: pine,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CustomPaint(
                      painter: const Streetscape(),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 30, 0, 32),
                        child: Text(
                          t('Voter\nregister', 'मतदाता\nसूची'),
                          style: const TextStyle(
                            fontSize: 30,
                            height: 1.22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    verifying
                        ? verify
                        : setup
                        ? t('Set up your login', 'नया खाता बनाएँ')
                        : signIn,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    verifying
                        ? t(
                            'Copy the confirmation link from your email and paste it here. If you already opened it, even if localhost appeared, go back and sign in.',
                            'ईमेल से पुष्टि का लिंक कॉपी करके यहाँ पेस्ट करें। अगर लिंक पहले ही खोल लिया है और localhost दिखा है, तो वापस जाकर लॉग इन करें।',
                          )
                        : t(
                            'Use an approved email for Ward 55.',
                            'वार्ड 55 के लिए स्वीकृत ईमेल का उपयोग करें।',
                          ),
                    style: const TextStyle(color: muted, fontSize: 15),
                  ),
                  const SizedBox(height: 22),
                  AutofillGroup(
                    child: Column(
                      children: [
                        TextField(
                          controller: email,
                          autofillHints: const [AutofillHints.email],
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enabled: !busy,
                          decoration: InputDecoration(
                            labelText: t('Email', 'ईमेल'),
                            prefixIcon: const Icon(Icons.mail_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (verifying)
                          TextField(
                            key: const ValueKey('confirmation'),
                            controller: confirmation,
                            autocorrect: false,
                            enableSuggestions: false,
                            obscureText: true,
                            enabled: !busy,
                            decoration: InputDecoration(
                              labelText: t(
                                'Confirmation link or code',
                                'पुष्टि लिंक या कोड',
                              ),
                              prefixIcon: const Icon(Icons.link),
                            ),
                            onSubmitted: (_) => submit(),
                          )
                        else
                          TextField(
                            controller: password,
                            autofillHints: [
                              setup
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            obscureText: hidden,
                            enabled: !busy,
                            autocorrect: false,
                            onSubmitted: (_) => submit(),
                            decoration: InputDecoration(
                              labelText: setup
                                  ? t('New password', 'नया पासवर्ड')
                                  : t('Password', 'पासवर्ड'),
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: hidden
                                    ? t('Show password', 'पासवर्ड दिखाएँ')
                                    : t('Hide password', 'पासवर्ड छिपाएँ'),
                                onPressed: () =>
                                    setState(() => hidden = !hidden),
                                icon: Icon(
                                  hidden
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (error case final problem?)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        t(problem.$1, problem.$2),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? t('Please wait…', 'कृपया प्रतीक्षा करें…')
                          : verifying
                          ? verify
                          : setup
                          ? t('Send confirmation', 'पुष्टि ईमेल भेजें')
                          : signIn,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => change(
                            mode == _Mode.signIn ? _Mode.setup : _Mode.signIn,
                          ),
                    child: Text(
                      mode == _Mode.signIn
                          ? t(
                              'First time? Set up login',
                              'पहली बार आए हैं? खाता बनाएँ',
                            )
                          : t('Back to sign in', 'लॉग इन पर वापस जाएँ'),
                    ),
                  ),
                  if (mode == _Mode.setup)
                    TextButton(
                      onPressed: busy ? null : () => change(_Mode.verify),
                      child: Text(
                        t(
                          'Already have a confirmation link?',
                          'पुष्टि का लिंक मिल चुका है?',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
