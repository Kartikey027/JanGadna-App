import 'package:supabase_flutter/supabase_flutter.dart';

import 'backend.dart';

/// Only use signup tokens issued by the configured project. Never visit pasted
/// URLs or forward their redirect targets, fragments, or other parameters.
String? signupToken(String input) {
  final uri = Uri.tryParse(input.trim());
  final project = Uri.parse(projectUrl);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.origin != project.origin ||
      uri.userInfo.isNotEmpty ||
      uri.path != '/auth/v1/verify' ||
      uri.hasFragment) {
    return null;
  }
  final values = uri.queryParametersAll;
  if (values['type']?.length != 1 ||
      values['type']!.single != 'signup' ||
      values['token']?.length != 1) {
    return null;
  }
  final hash = values['token']!.single;
  if (!RegExp(r'^[a-zA-Z0-9_-]{32,256}$').hasMatch(hash)) return null;
  return hash;
}

Future<void> confirmSignup(
  GoTrueClient auth,
  String email,
  String input,
) async {
  final token = input.trim();
  if (RegExp(r'^\d{6,10}$').hasMatch(token)) {
    await auth.verifyOTP(email: email, token: token, type: OtpType.email);
  } else {
    final hash = signupToken(token);
    if (hash == null) throw const FormatException();
    await auth.verifyOTP(tokenHash: hash, type: OtpType.signup);
  }
}
