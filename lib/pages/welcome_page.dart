import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.client, required this.onDemo});

  final SupabaseClient? client;
  final VoidCallback onDemo;

  void _openAuth(BuildContext context, {required bool creating}) =>
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AuthPage(client: client, creating: creating)),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget feature(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggle(), SizedBox(width: 8)]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(28)),
                      child: Icon(Icons.monitor_heart_outlined,
                          size: 48, color: colors.onPrimaryContainer),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Antenatal Watch',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Stillbirth warning signs and risk factors, for doctors',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  feature(Icons.warning_amber_rounded,
                      'Flags warning signs that need assessment now'),
                  feature(Icons.fact_check_outlined,
                      'Lists known risk factors for each pregnancy'),
                  feature(Icons.event_available_outlined,
                      'Keeps visits and follow-ups in one place'),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => _openAuth(context, creating: false),
                    child: const Text('Sign in'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => _openAuth(context, creating: true),
                    child: const Text('Create account'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onDemo,
                    child: const Text('Try the demo with made-up patients'),
                  ),
                  const SizedBox(height: 16),
                  Text(disclaimer,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sign in, or create a doctor account.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.client, required this.creating});

  final SupabaseClient? client;
  final bool creating;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _specialty = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late bool _creating = widget.creating;
  bool _busy = false;
  bool _hidden = true;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    for (final c in [_name, _specialty, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final auth = widget.client?.auth;
    if (auth == null) {
      setState(() => _error = 'No server is set up. Try the demo instead.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      // A successful sign-in is picked up by the app, which leaves this page.
      if (_creating) {
        final response = await auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {
            'full_name': _name.text.trim(),
            'specialty': _specialty.text.trim(),
          },
          emailRedirectTo: kIsWeb ? Uri.base.origin : null,
        );
        if (mounted && response.session == null) {
          setState(() {
            _creating = false;
            // Supabase answers the same way for an existing account and sends
            // nothing, so say so without revealing which case this is.
            _notice = 'Check your email and open the confirmation link, then '
                'sign in here. No email is sent if you already have an '
                'account: just sign in.';
          });
        }
      } else {
        await auth.signInWithPassword(
            email: _email.text.trim(), password: _password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Auth failed: $e');
      if (mounted) {
        setState(() => _error =
            'Could not reach the server. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(
        title: Text(_creating ? 'Create account' : 'Sign in'),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      body: PageBody(
        maxWidth: 420,
        children: [
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('I have an account')),
              ButtonSegment(value: true, label: Text('I am new')),
            ],
            selected: {_creating},
            showSelectedIcon: false,
            onSelectionChanged: (choice) => setState(() {
              _creating = choice.first;
              _error = null;
              _notice = null;
            }),
          ),
          const SizedBox(height: 20),
          if (_notice != null) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.mark_email_unread_outlined),
                title: Text(_notice!),
              ),
            ),
            gap,
          ],
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_creating) ...[
                    TextFormField(
                      key: const Key('name'),
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Enter your name'
                          : null,
                    ),
                    gap,
                    TextFormField(
                      controller: _specialty,
                      decoration: const InputDecoration(
                          labelText: 'Specialty (optional)'),
                      textInputAction: TextInputAction.next,
                    ),
                    gap,
                  ],
                  TextFormField(
                    key: const Key('email'),
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch((v ?? '').trim())
                        ? null
                        : 'Enter a valid email address',
                  ),
                  gap,
                  TextFormField(
                    key: const Key('password'),
                    controller: _password,
                    obscureText: _hidden,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _hidden ? 'Show password' : 'Hide password',
                        icon: Icon(_hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _hidden = !_hidden),
                      ),
                    ),
                    autofillHints: [
                      _creating
                          ? AutofillHints.newPassword
                          : AutofillHints.password
                    ],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) => (v ?? '').length >= 8
                        ? null
                        : 'Use at least 8 characters',
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            gap,
            Text(_error!, style: TextStyle(color: colors.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('submit'),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_creating ? 'Create account' : 'Sign in'),
          ),
        ],
      ),
    );
  }
}
