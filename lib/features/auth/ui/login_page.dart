import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/dio_client.dart';
import '../data/auth_api.dart';
import '../state/auth_controller.dart';
import 'verification_code_input.dart';

const _ink = Color(0xff0d2232);
const _purple = Color(0xff57058e);
const _outline = Color(0xff516d7e);
const _body = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 15,
  height: 1.5,
  color: _ink,
);
const _action = TextStyle(
  fontFamily: 'Poppins',
  fontSize: 14,
  fontWeight: FontWeight.w600,
);

enum _Step { login, request, verify, reset }

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  String? _grant;
  bool _confirmationHidden = true;
  final _code = TextEditingController();
  _Step _step = _Step.login;
  bool _busy = false, _hidden = true;
  Map<TextEditingController, String> _errors = {};
  bool _sendingCode = false;
  int _sendId = 0;
  Timer? _cooldown;
  String? _cooldownEmail;
  int _remaining = 0;

  void _startCooldown(String email, int seconds) {
    _cooldown?.cancel();
    _cooldownEmail = email.toLowerCase();
    _remaining = seconds;
    _cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = seconds - timer.tick;
      if (left <= 0) timer.cancel();
      setState(() => _remaining = left > 0 ? left : 0);
    });
  }

  bool get _waiting =>
      _remaining > 0 && _cooldownEmail == _email.text.trim().toLowerCase();

  @override
  void dispose() {
    _cooldown?.cancel();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _changeStep(_Step step, {String? grant}) {
    FocusScope.of(context).unfocus();
    _password.clear();
    _confirmation.clear();
    _code.clear();
    setState(() {
      _sendId++;
      _sendingCode = false;
      _step = step;
      _grant = grant;
      _confirmationHidden = true;
      _hidden = true;
      _errors.clear();
    });
  }

  void _back() {
    if (_busy) return;
    if (_step == _Step.login) {
      context.pop();
    } else {
      // The verified code is already consumed. Go back to request a fresh one.
      _changeStep(_step == _Step.request ? _Step.login : _Step.request);
    }
  }

  Future<void> _sendCode(String email, {required bool resend}) async {
    if (_sendingCode) return;
    if (!resend) _changeStep(_Step.verify);
    if (_waiting) return;
    final id = ++_sendId;
    setState(() {
      _sendingCode = true;
      _errors.clear();
    });
    try {
      await ref.read(authApiProvider).requestPasswordReset(email);
      if (!mounted || id != _sendId) return;
      _startCooldown(email, 30);
      if (resend) {
        _code.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Check your inbox for a new code.')),
        );
      }
    } catch (e) {
      if (!mounted || id != _sendId) return;
      if (e is DioException && e.response?.statusCode == 429) {
        final retry = int.tryParse(
          e.response?.headers.value('retry-after') ?? '',
        );
        _startCooldown(email, retry != null && retry > 0 ? retry : 30);
      }
      _showApiError(e);
    } finally {
      if (mounted && id == _sendId) setState(() => _sendingCode = false);
    }
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    final code = _code.text;
    final errors = <TextEditingController, String>{};
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      errors[_email] = 'Enter a valid email address.';
    }
    if (_step == _Step.login && password.isEmpty) {
      errors[_password] = 'Enter your password.';
    } else if (_step == _Step.verify && !resend && code.length != 4) {
      errors[_code] = 'Enter the 4-digit code.';
    } else if (_step == _Step.reset) {
      if (password.runes.length < 8 || utf8.encode(password).length > 72) {
        errors[_password] = 'Use at least 8 characters and at most 72 bytes.';
      } else if (password != _confirmation.text) {
        errors[_confirmation] = 'Passwords do not match.';
      }
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    if (_step == _Step.request || resend) {
      await _sendCode(email, resend: resend);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors.clear();
    });
    try {
      final auth = ref.read(authControllerProvider.notifier);
      if (_step == _Step.reset) {
        await auth.resetPassword(_grant!, password, _confirmation.text);
      } else if (_step == _Step.verify) {
        final grant = await ref
            .read(authApiProvider)
            .verifyPasswordReset(email, code);
        if (mounted) _changeStep(_Step.reset, grant: grant);
      } else {
        await auth.login(email, password);
      }
    } catch (e) {
      if (!mounted) return;
      if (_step == _Step.reset &&
          e is DioException &&
          e.response?.statusCode == 401) {
        _changeStep(_Step.request);
      }
      _showApiError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showApiError(Object error) {
    final field = switch (_step) {
      _Step.login => _password,
      _Step.request => _email,
      _Step.verify => _code,
      _Step.reset => _confirmation,
    };
    final message = error is DioException && error.response?.statusCode == 429
        ? 'Too many requests. Please try again later.'
        : apiError(error);
    setState(() => _errors = {field: message});
  }

  List<Widget> _errorBelow(TextEditingController field) {
    final error = _errors[field];
    if (error == null) return const [];
    return [
      Padding(
        padding: EdgeInsets.only(top: 6, left: field == _code ? 0 : 12),
        child: Semantics(
          liveRegion: true,
          child: Text(
            error,
            textAlign: field == _code ? TextAlign.center : TextAlign.start,
            style: _body.copyWith(fontSize: 13, color: Colors.red.shade800),
          ),
        ),
      ),
    ];
  }

  Widget _field(
    TextEditingController controller,
    String hint,
    String autofill,
  ) {
    final confirm = controller == _confirmation;
    final secret = controller == _password || confirm;
    final hidden = confirm ? _confirmationHidden : _hidden;
    final done =
        confirm || _step == _Step.request || (_step == _Step.login && secret);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(32),
      borderSide: const BorderSide(color: _outline),
    );
    return TextField(
      key: ValueKey(hint),
      controller: controller,
      enabled: !_busy,
      style: _body,
      autofillHints: [autofill],
      keyboardType: secret
          ? TextInputType.visiblePassword
          : TextInputType.emailAddress,
      obscureText: secret && hidden,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: done ? TextInputAction.done : TextInputAction.next,
      onSubmitted: (_) {
        if (done) _submit();
      },
      onChanged: (_) {
        if (_errors.isEmpty) return;
        setState(() {
          if (_step == _Step.login) {
            _errors.remove(controller);
          } else {
            _errors.clear();
          }
        });
      },
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _body.copyWith(color: _outline),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: _purple),
        ),
        suffixIcon: secret
            ? IconButton(
                tooltip: confirm
                    ? (hidden ? 'Show confirmation' : 'Hide confirmation')
                    : (hidden ? 'Show password' : 'Hide password'),
                onPressed: () => setState(() {
                  if (confirm) {
                    _confirmationHidden = !hidden;
                  } else {
                    _hidden = !hidden;
                  }
                }),
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: const Color(0xff898d94),
                  size: 19,
                ),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final login = _step == _Step.login;
    return PopScope(
      canPop: login && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 488),
              child: AutofillGroup(
                child: LayoutBuilder(
                  builder: (_, bounds) => _form(login, bounds.maxHeight < 640),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(bool login, bool compact) {
    final reset = _step == _Step.reset;
    final (title, description, action) = switch (_step) {
      _Step.login => (
        'Welcome back',
        'Please enter your email & password to sign in.',
        'Log In',
      ),
      _Step.request => (
        'Forgot password?',
        'Enter your email address and we’ll send you a code to reset your password.',
        'Send code',
      ),
      _Step.verify => (
        'Verify your email',
        'Enter the 4-digit code sent to your email address.',
        'Verify code',
      ),
      _Step.reset => ('Create new password', '', 'Reset password'),
    };
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final fields = <Widget>[
      Align(
        alignment: Alignment.centerLeft,
        child: IconButton(
          tooltip: 'Back',
          onPressed: _busy ? null : _back,
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.arrow_back_ios_new, size: 24, color: _ink),
        ),
      ),
      SizedBox(height: compact ? 4 : 19),
      Text(
        title,
        style: _body.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
      ),
      if (!reset) ...[
        const SizedBox(height: 10),
        Text(description, style: _body),
      ],
      SizedBox(
        height: compact
            ? 8
            : reset
            ? 31
            : login
            ? 15
            : 24,
      ),
      if (login || _step == _Step.request)
        _field(
          _email,
          'Email',
          login ? AutofillHints.username : AutofillHints.email,
        ),
      ..._errorBelow(_email),
      if (_step == _Step.request) ...[
        const SizedBox(height: 32),
        _hint('We’ll send a verification code to your inbox.'),
      ],
      if (_step == _Step.verify) ..._verification(compact),
      if (login) ...[
        const SizedBox(height: 13),
        _field(_password, 'Password', AutofillHints.password),
        ..._errorBelow(_password),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: _purple,
              padding: EdgeInsets.zero,
              textStyle: _body.copyWith(fontSize: 14),
            ),
            onPressed: _busy ? null : () => _changeStep(_Step.request),
            child: const Text('Forgot password?'),
          ),
        ),
      ],
      if (reset) ...[
        _field(_password, 'New password', AutofillHints.newPassword),
        ..._errorBelow(_password),
        const SizedBox(height: 14),
        _field(
          _confirmation,
          'Confirm new password',
          AutofillHints.newPassword,
        ),
        ..._errorBelow(_confirmation),
      ],
    ];
    // Leave extra room above Android navigation controls on tall phones.
    final bottomGap = keyboardOpen
        ? 12.0
        : compact
        ? 24.0
        : 44.0;
    final actions = <Widget>[
      SizedBox(height: compact ? 4 : 12),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _purple,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 49),
          textStyle: _action,
        ),
        onPressed: _busy ? null : _submit,
        child: Text(_busy ? 'Please wait…' : action),
      ),
      if (!keyboardOpen) ...[
        const SizedBox(height: 10),
        Visibility(
          visible: login,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Don’t have an account?',
                style: _action.copyWith(color: const Color(0xff665e6b)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _purple,
                  textStyle: _action,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _busy ? null : () => context.push('/signup'),
                child: const Text('Sign Up'),
              ),
            ],
          ),
        ),
      ],
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, bottomGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(_step),
              padding: const EdgeInsets.only(top: 2),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: fields,
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }

  Widget _hint(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: _body.copyWith(fontSize: 12, color: const Color(0xff787477)),
  );

  List<Widget> _verification(bool compact) => [
    Row(
      children: [
        Expanded(
          child: Text(_email.text.trim(), style: _action.copyWith(color: _ink)),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: _purple,
            textStyle: _action,
            padding: EdgeInsets.zero,
          ),
          onPressed: _busy ? null : () => _changeStep(_Step.request),
          child: const Text('Change'),
        ),
      ],
    ),
    SizedBox(height: compact ? 0 : 12),
    VerificationCodeInput(
      digits: 4,
      controller: _code,
      enabled: !_busy,
      onSubmit: () => _submit(),
      onChange: () {
        if (_errors.isNotEmpty) setState(_errors.clear);
      },
    ),
    ..._errorBelow(_code),
    SizedBox(height: compact ? 4 : 19),
    TextButton(
      style: TextButton.styleFrom(
        foregroundColor: _purple,
        textStyle: _body.copyWith(fontSize: 14),
      ),
      onPressed: _busy || _sendingCode || _waiting
          ? null
          : () => _submit(resend: true),
      child: Text(_waiting ? 'Resend code in ${_remaining}s' : 'Resend code'),
    ),
    SizedBox(height: compact ? 0 : 10),
    if (_errors.isEmpty) _hint('Check your spam folder, too.'),
  ];
}
