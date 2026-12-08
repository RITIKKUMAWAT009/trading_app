import 'package:flutter/services.dart';

/// Code points of the digit "0" in common scripts. Each script's digits are
/// 10 contiguous code points (e.g. Devanagari ०-९ = U+0966..U+096F).
const _zeroes = <int>[
  0x0660, // Arabic-Indic
  0x06F0, // Extended Arabic-Indic
  0x0966, // Devanagari (Hindi, Marathi)
  0x09E6, // Bengali
  0x0A66, // Gurmukhi
  0x0AE6, // Gujarati
  0x0B66, // Odia
  0x0BE6, // Tamil
  0x0C66, // Telugu
  0x0CE6, // Kannada
  0x0D66, // Malayalam
  0xFF10, // Fullwidth
];

/// Converts digits from any supported script to ASCII 0-9.
/// iOS shows native digits on the numeric keyboard for some locales (e.g. Hindi).
String normalizeDigits(String input) {
  final out = StringBuffer();
  for (final r in input.runes) {
    var mapped = r;
    for (final z in _zeroes) {
      if (r >= z && r <= z + 9) {
        mapped = 0x30 + (r - z);
        break;
      }
    }
    out.writeCharCode(mapped);
  }
  return out.toString();
}

class NormalizeDigitsFormatter extends TextInputFormatter {
  const NormalizeDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = normalizeDigits(newValue.text);
    if (text == newValue.text) return newValue;
    // Same length (1 code unit -> 1 code unit), so selection stays valid.
    return newValue.copyWith(text: text);
  }
}
