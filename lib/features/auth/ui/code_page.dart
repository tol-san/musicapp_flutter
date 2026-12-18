import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../state/auth_controller.dart';

class CodePage extends ConsumerStatefulWidget {
  const CodePage({super.key, required this.email});
  final String email;
  @override
  ConsumerState<CodePage> createState() => _CodePageState();
}

class _CodePageState extends ConsumerState<CodePage> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _verify() async {
    setState(() { _busy = true; _error = null; });
    try {
      await ref.read(authControllerProvider.notifier)
          .verifyCode(widget.email, _code.text.trim());
      // router redirect moves us to '/' automatically
    } catch (e) {
      setState(() => _error = apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text('Enter the 6-digit code sent to ${widget.email}'),
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autofillHints: const [AutofillHints.oneTimeCode],
              onChanged: (v) { if (v.length == 6 && !_busy) _verify(); },
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _verify, child: const Text('Verify')),
            TextButton(
              onPressed: _busy ? null : () => ref
                  .read(authControllerProvider.notifier).sendCode(widget.email),
              child: const Text('Resend code'),
            ),
          ]),
        ),
      );
}