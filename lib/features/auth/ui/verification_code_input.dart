import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// One editable field supports paste, backspace and OS one-time-code autofill.
class VerificationCodeInput extends StatelessWidget {
  const VerificationCodeInput({
    super.key,
    required this.digits,
    required this.controller,
    required this.enabled,
    required this.onSubmit,
    required this.onChange,
  });
  final int digits;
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
              for (int i = 0; i < digits; i++) ...[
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
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        color: Color(0xff0d2232),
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
          label: '$digits-digit verification code',
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            showCursor: false,
            style: const TextStyle(color: Colors.transparent),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(digits),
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
