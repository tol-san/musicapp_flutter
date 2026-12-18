import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/dio_client.dart';
import '../data/auth_api.dart';
import '../state/auth_controller.dart';

const _ink = Color(0xff0d2232);
const _purple = Color(0xff57058e);
const _outline = Color(0xff516d7e);
const _muted = Color(0xff8b9eab);
const _body = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.5,
  color: _ink,
);
const _small = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 12,
  height: 1.5,
  color: _muted,
  fontWeight: FontWeight.w500,
);

enum _Step {
  email('What’s your email?', 'Next'),
  code('Verify code', 'Verify code'),
  password('Create Password', 'Next'),
  name('What is your name?', 'Create an Account');

  const _Step(this.question, this.action);
  final String question, action;
}

class SignupPage extends ConsumerStatefulWidget {
  const SignupPage({super.key});
  @override
  ConsumerState<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends ConsumerState<SignupPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  _Step _step = _Step.email;
  bool _hidden = true, _news = false, _sharing = false, _busy = false;
  String? _error, _grant;

  @override
  void dispose() {
    for (final field in [_email, _code, _password, _name]) {
      field.dispose();
    }
    super.dispose();
  }

  void _back() {
    if (_busy) return;
    if (_step == _Step.email) {
      context.canPop() ? context.pop() : context.go('/get-started');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _hidden = true;
      _step = _Step.values[_step.index - 1];
    });
  }

  String? _validate() {
    switch (_step) {
      case _Step.email:
        final email = _email.text.trim();
        if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
            utf8.encode(email).length > 254) {
          return 'Enter a valid email address.';
        }
      case _Step.code:
        if (_code.text.length != 4) return 'Enter all four digits.';
      case _Step.password:
        if (_password.text.runes.length < 9) {
          return 'Use at least 9 characters.';
        }
        if (utf8.encode(_password.text).length > 72) {
          return 'Choose a shorter password (maximum 72 bytes).';
        }
      case _Step.name:
        if (_name.text.trim().isEmpty) return 'Enter your name.';
        if (_name.text.trim().runes.length > 100) {
          return 'Use 100 characters or fewer.';
        }
    }
    return null;
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy) return;
    final message = resend ? null : _validate();
    if (message != null) {
      setState(() => _error = message);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    try {
      if (_step == _Step.email || resend) {
        await ref.read(authApiProvider).startSignup(email);
        if (!mounted) return;
        _grant = null;
        _code.clear();
        if (resend) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('A new code was sent.')));
          return;
        }
      } else if (_step == _Step.code && _grant == null) {
        _grant = await ref
            .read(authApiProvider)
            .verifySignup(email, _code.text);
      } else if (_step == _Step.name) {
        await ref
            .read(authControllerProvider.notifier)
            .createAccount(
              grant: _grant!,
              password: _password.text,
              name: _name.text.trim(),
              news: _news,
              sharing: _sharing,
            );
        return;
      }
      if (mounted) setState(() => _step = _Step.values[_step.index + 1]);
    } catch (e) {
      if (mounted) setState(() => _error = apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _step == _Step.name;
    final bottom = MediaQuery.viewInsetsOf(context).bottom > 0 ? 12.0 : 48.0;
    return PopScope(
      canPop: !_busy && _step == _Step.email,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: const Color(0xfff6fcff),
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        key: ValueKey(_step),
                        padding: EdgeInsets.zero,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: IconButton(
                                onPressed: _busy ? null : _back,
                                tooltip: 'Back',
                                icon: const Icon(
                                  Icons.arrow_back_ios_new,
                                  size: 22,
                                  color: _ink,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: _step == _Step.email ? 14 : 10),
                          Text(
                            'Create Account',
                            textAlign: TextAlign.center,
                            style: _body.copyWith(
                              fontSize: 23,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 23),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 27),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _step.question,
                                  style: _body.copyWith(
                                    fontSize: 20,
                                    fontWeight: _step == _Step.email
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (_step == _Step.code)
                                  ..._verification()
                                else
                                  ..._entry(),
                                if (_error != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        _error!,
                                        style: _body.copyWith(
                                          color: Colors.red.shade800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (last) ..._policies(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        last ? 27 : 18,
                        12,
                        last ? 27 : 18,
                        bottom.clamp(
                          MediaQuery.paddingOf(context).bottom,
                          double.infinity,
                        ),
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _purple,
                          disabledBackgroundColor: _purple,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 49),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              _step == _Step.code ? 25 : 20,
                            ),
                          ),
                        ),
                        onPressed: _busy ? null : () => _submit(),
                        child: _busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _step.action,
                                style: _body.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _entry() {
    final password = _step == _Step.password;
    final (controller, hint, help, keyboard, autofill) = switch (_step) {
      _Step.email => (
        _email,
        'Email',
        'You’ll need to confirm this email later.',
        TextInputType.emailAddress,
        AutofillHints.email,
      ),
      _Step.password => (
        _password,
        'Password',
        'Use more than 8 Characters.',
        TextInputType.visiblePassword,
        AutofillHints.newPassword,
      ),
      _Step.name => (
        _name,
        'Name',
        'This will appear on your Harmony Profile',
        TextInputType.name,
        AutofillHints.name,
      ),
      _Step.code => throw StateError('Code has its own input'),
    };
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(32),
      borderSide: const BorderSide(color: _outline),
    );
    return [
      TextField(
        controller: controller,
        enabled: !_busy,
        style: _body.copyWith(color: _outline),
        keyboardType: keyboard,
        autofillHints: [autofill],
        obscureText: password && _hidden,
        textCapitalization: _step == _Step.name
            ? TextCapitalization.words
            : TextCapitalization.none,
        autocorrect: false,
        enableSuggestions: !password,
        onSubmitted: (_) {
          if (_step != _Step.name) _submit();
        },
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: _body.copyWith(color: _outline),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 13,
          ),
          enabledBorder: border,
          border: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: _purple),
          ),
          suffixIcon: password
              ? IconButton(
                  tooltip: _hidden ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: const Color(0xff898d94),
                    size: 19,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                )
              : null,
        ),
      ),
      const SizedBox(height: 8),
      Text(help, style: _body),
    ];
  }

  List<Widget> _verification() {
    final parts = _email.text.trim().split('@');
    final local = parts.first.characters;
    final suffix = local.length > 2
        ? local.skip(local.length - 2).toString()
        : '';
    return [
      const SizedBox(height: 2),
      Text(
        'Enter the 4-digit code sent to your email\n*****$suffix@${parts.last}',
        style: _body,
      ),
      const SizedBox(height: 20),
      _CodeInput(
        controller: _code,
        enabled: !_busy,
        onSubmit: () => _submit(),
        onChange: () => _grant = null,
      ),
      const SizedBox(height: 19),
      TextButton(
        onPressed: _busy ? null : () => _submit(resend: true),
        child: Text(
          'Resend code',
          style: _body.copyWith(color: _purple, fontSize: 14),
        ),
      ),
    ];
  }

  List<Widget> _policies() => [
    const Padding(
      padding: EdgeInsets.fromLTRB(7, 28, 7, 48),
      child: Divider(height: 1, color: Color(0xffe1e6e9)),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 27),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Terms of Use',
            style: _small.copyWith(color: const Color(0xff00afff)),
          ),
          const SizedBox(height: 20),
          const Text(
            'By tapping on “Create account”, you agree to the Harmony Terms of Use.',
            style: _small,
          ),
          const SizedBox(height: 14),
          const Text(
            'To learn more about how Harmony collects, uses, shares and protects your personal data, please see the Harmony Privacy Policy.',
            style: _small,
          ),
          const SizedBox(height: 28),
          Text(
            'Privacy Policy',
            style: _small.copyWith(color: _ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          _choice(
            'Please send me news and offers from Noise 7.',
            _news,
            () => setState(() => _news = !_news),
          ),
          _choice(
            'Share my registration data with Noise 7’s content providers for marketing purposes.',
            _sharing,
            () => setState(() => _sharing = !_sharing),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  ];

  Widget _choice(String label, bool checked, VoidCallback toggle) => Semantics(
    checked: checked,
    child: InkWell(
      onTap: _busy ? null : toggle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(child: Text(label, style: _small)),
            const SizedBox(width: 10),
            Icon(
              checked ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 26,
              color: checked ? _purple : _muted,
            ),
          ],
        ),
      ),
    ),
  );
}

// One editable field supports paste, backspace and OS one-time-code autofill.
class _CodeInput extends StatelessWidget {
  const _CodeInput({
    required this.controller,
    required this.enabled,
    required this.onSubmit,
    required this.onChange,
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmit, onChange;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => ExcludeSemantics(
          child: Row(
            children: [
              for (int i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xfff8f8f8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xffc2b8cb)),
                    ),
                    child: Text(
                      i < value.text.length ? value.text[i] : '',
                      style: _body.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 23,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      Positioned.fill(
        child: Semantics(
          label: 'Four-digit verification code',
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            showCursor: false,
            style: const TextStyle(color: Colors.transparent),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(border: InputBorder.none),
            onChanged: (_) => onChange(),
            onSubmitted: (_) => onSubmit(),
          ),
        ),
      ),
    ],
  );
}
