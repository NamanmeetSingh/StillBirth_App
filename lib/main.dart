import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data.dart';
import 'pages/home_shell.dart';
import 'pages/welcome_page.dart';
import 'sample_data.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  SupabaseClient? client;
  try {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    client = Supabase.instance.client;
  } catch (e) {
    // The demo still works without a server.
    debugPrint('Supabase is not available: $e');
  }

  runApp(AntenatalApp(theme: ThemeController(prefs), client: client));
}

class AntenatalApp extends StatefulWidget {
  const AntenatalApp({super.key, required this.theme, this.client});

  final ThemeController theme;

  /// Null when there is no server, as in tests.
  final SupabaseClient? client;

  @override
  State<AntenatalApp> createState() => _AntenatalAppState();
}

class _AntenatalAppState extends State<AntenatalApp> {
  AppState? _session;
  StreamSubscription<AuthState>? _authChanges;

  @override
  void initState() {
    super.initState();
    final auth = widget.client?.auth;
    if (auth == null) return;
    _session = _sessionFor(auth.currentUser);
    _authChanges = auth.onAuthStateChange.listen(
      (change) => _follow(change.session?.user),
      // A failed token refresh, for example while offline.
      onError: (Object e) => debugPrint('Auth: $e'),
    );
  }

  @override
  void dispose() {
    _authChanges?.cancel();
    _session?.dispose();
    super.dispose();
  }

  AppState? _sessionFor(User? user) {
    if (user == null) return null;
    final about = user.userMetadata ?? const {};
    final name = (about['full_name'] as String?)?.trim() ?? '';
    return AppState(
      backend: SupabaseBackend(widget.client!),
      doctorName: name.isEmpty ? (user.email ?? 'Doctor') : name,
      specialty: (about['specialty'] as String?) ?? '',
      email: user.email,
      userId: user.id,
      signOut: () => widget.client!.auth.signOut(),
    )..reload();
  }

  void _follow(User? user) {
    // Ignore token refreshes, and do not drop the demo for "nobody signed in".
    if (user?.id == _session?.userId) return;
    _replaceSession(_sessionFor(user));
  }

  void _startDemo() => _replaceSession(AppState(
        backend: MemoryBackend(sampleData(DateTime.now())),
        doctorName: 'Dr. Meera Menon',
        specialty: 'Obstetrics & Gynaecology',
        signOut: () => _replaceSession(null),
      )..reload());

  void _replaceSession(AppState? next) {
    final old = _session;
    setState(() => _session = next);
    // Its screens are still on display until this frame is over.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return ThemeScope(
      controller: widget.theme,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: widget.theme,
        builder: (context, mode, _) => MaterialApp(
          // A new key on sign-in and sign-out throws away the old screens.
          key: ObjectKey(session),
          title: 'Antenatal Watch',
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: mode,
          builder: (context, child) => session == null
              ? child!
              : AppScope(state: session, child: child!),
          home: session == null
              ? WelcomePage(client: widget.client, onDemo: _startDemo)
              : const HomeShell(),
        ),
      ),
    );
  }
}
