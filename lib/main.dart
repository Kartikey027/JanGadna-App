import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'art.dart';
import 'backend.dart';
import 'register.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await connect();
  runApp(const JanGadna());
}

ThemeData registerTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: pine,
  ).copyWith(primary: pine, surface: Colors.white, onSurface: dark);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xffd6e1dc)),
  );
  return ThemeData(
    colorScheme: scheme,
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
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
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

class JanGadna extends StatelessWidget {
  const JanGadna({super.key});
  @override
  Widget build(BuildContext context) {
    final db = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      builder: (context, state) {
        final user = db.auth.currentUser;
        return MaterialApp(
          key: ValueKey(user?.id),
          title: 'JanGadna',
          debugShowCheckedModeBanner: false,
          theme: registerTheme(),
          home: user == null
              ? const LoginPage()
              : RegisterPage(
                  store: CloudRegister(db),
                  signOut: () => db.auth.signOut(scope: SignOutScope.local),
                ),
        );
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false, hidden = true, setup = false;
  String? error, info;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = info = null;
    });
    try {
      if (!email.text.contains('@') || password.text.isEmpty) {
        error = 'Enter your email and password.';
        return;
      }
      final auth = Supabase.instance.client.auth;
      if (setup) {
        if (password.text.length < 10) {
          error = 'Choose a password with at least 10 characters.';
          return;
        }
        await auth.signUp(email: email.text.trim(), password: password.text);
        info =
            'Open the confirmation link in your email, then return here and sign in.';
        setup = false;
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on AuthException catch (e) {
      error = switch (e.code) {
        'invalid_credentials' =>
          'Check your email and password. New here? Set up your login below.',
        'email_not_confirmed' => 'Confirm your email first, then sign in.',
        _ =>
          setup
              ? 'Could not send confirmation. Ask the project owner to create your login in Supabase Authentication.'
              : 'Sign-in failed. Check your details and try again.',
      };
    } catch (_) {
      error = 'Check your connection and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Brand(),
                const SizedBox(height: 26),
                Container(
                  decoration: BoxDecoration(
                    color: pine,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: const CustomPaint(
                    painter: Streetscape(),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 30, 0, 32),
                      child: Text(
                        'Voter\nregister',
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.12,
                          letterSpacing: -.7,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  setup ? 'Set up your login' : 'Sign in',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Use an approved email for this neighbourhood.',
                  style: TextStyle(color: muted, fontSize: 15),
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
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: password,
                        autofillHints: [
                          setup
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        obscureText: hidden,
                        autocorrect: false,
                        onSubmitted: (_) => submit(),
                        decoration: InputDecoration(
                          labelText: setup ? 'New password' : 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: hidden ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => hidden = !hidden),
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
                if (error != null || info != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      error ?? info!,
                      style: TextStyle(
                        color: error != null
                            ? Theme.of(context).colorScheme.error
                            : pine,
                      ),
                    ),
                  ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(
                    busy
                        ? 'Please wait…'
                        : setup
                        ? 'Send confirmation'
                        : 'Sign in',
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          setup = !setup;
                          info = error = null;
                          password.clear();
                        }),
                  child: Text(
                    setup ? 'Back to sign in' : 'First time? Set up login',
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
