import 'package:flutter/material.dart';

import '../chat/controller.dart';
import '../transport.dart';
import 'theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});
  final ChatController session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  late final _endpoint = TextEditingController(text: widget.session.endpoint);
  bool _mask = true, _signup = false;

  void _submit() async {
    if (widget.session.signingIn || !_form.currentState!.validate()) return;
    await widget.session.signIn(
      _endpoint.text,
      _username.text,
      _password.text,
      signup: _signup,
    );
    if (mounted && widget.session.signedIn) _password.clear();
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _endpoint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.session;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            return Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  28,
                  bounds.maxHeight < 550 ? 24 : 52,
                  28,
                  32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 464),
                  child: AutofillGroup(
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: CircleAvatar(
                              radius: 36,
                              backgroundColor: context.colors.surfaceContainer,
                              child: Icon(
                                Icons.auto_awesome_outlined,
                                size: 36,
                                color: context.colors.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            _signup ? 'Create your account' : 'Welcome back',
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _signup
                                ? 'Your own chats and projects, in one place.'
                                : 'Sign in to continue your chats and projects.',
                            style: TextStyle(
                              fontSize: 16,
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 22),
                          TextFormField(
                            initialValue: Bridge.browser
                                ? Uri.base.origin
                                : null,
                            controller: Bridge.browser ? null : _endpoint,
                            readOnly: Bridge.browser,
                            decoration: const InputDecoration(
                              labelText: 'Server URL',
                            ),
                            keyboardType: TextInputType.url,
                            textInputAction: TextInputAction.next,
                            enabled: !c.signingIn,
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _username,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                            ),
                            autofillHints: const [AutofillHints.username],
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            enabled: !c.signingIn,
                            validator: (value) => value?.trim().isEmpty != false
                                ? 'Enter your username.'
                                : null,
                          ),
                          const SizedBox(height: 13),
                          TextFormField(
                            controller: _password,
                            obscureText: _mask,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: [
                              _signup
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            enabled: !c.signingIn,
                            textInputAction: TextInputAction.go,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              suffixIcon: IconButton(
                                tooltip: _mask
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(() => _mask = !_mask),
                                icon: Icon(
                                  _mask
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => value?.isEmpty != false
                                ? 'Enter your password.'
                                : null,
                          ),
                          if (c.signInError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 13),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  c.signInError!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 21),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                            onPressed: c.signingIn ? null : _submit,
                            child: c.signingIn
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(_signup ? 'Create account' : 'Sign in'),
                          ),
                          const SizedBox(height: 7),
                          TextButton(
                            onPressed: c.signingIn
                                ? null
                                : () => setState(() => _signup = !_signup),
                            child: Text(
                              _signup
                                  ? 'Already have an account? Sign in'
                                  : 'New here? Create an account',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
