import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Terms shown in the registration and in the profile.
const termsAssetPath = 'docs/terminos-y-condiciones-shareway.md';

/// Sections of the terms that cover personal data and location.
const privacySectionNumbers = {10, 13};

Future<String> loadTermsText([AssetBundle? bundle]) =>
    (bundle ?? rootBundle).loadString(termsAssetPath);

/// Keeps the `## N. ...` sections of a Markdown [text] whose number is in
/// [numbers], in their original order.
String extractSections(String text, Set<int> numbers) {
  final heading = RegExp(r'^##\s+(\d+)\.');
  final kept = <String>[];
  var keep = false;
  for (final line in text.split('\n')) {
    if (line.startsWith('#')) {
      final match = heading.firstMatch(line);
      keep = match != null && numbers.contains(int.parse(match.group(1)!));
    }
    if (keep) kept.add(line);
  }
  return kept.join('\n').trim();
}

/// Read-only legal text inside the app (Términos, Privacidad).
class LegalTextScreen extends StatefulWidget {
  const LegalTextScreen({
    super.key,
    required this.title,
    this.sectionNumbers,
    this.bundle,
  });

  /// Terms and conditions (whole document).
  const LegalTextScreen.terms({Key? key, AssetBundle? bundle})
    : this(key: key, title: 'Términos y condiciones', bundle: bundle);

  /// Privacy: the personal data and location sections of the terms.
  const LegalTextScreen.privacy({Key? key, AssetBundle? bundle})
    : this(
        key: key,
        title: 'Privacidad',
        sectionNumbers: privacySectionNumbers,
        bundle: bundle,
      );

  final String title;

  /// Only these sections are shown; `null` shows the whole document.
  final Set<int>? sectionNumbers;
  final AssetBundle? bundle;

  @override
  State<LegalTextScreen> createState() => _LegalTextScreenState();
}

class _LegalTextScreenState extends State<LegalTextScreen> {
  late final Future<String> _text = _load();

  Future<String> _load() async {
    final text = await loadTermsText(widget.bundle);
    final numbers = widget.sectionNumbers;
    return numbers == null ? text : extractSections(text, numbers);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: _text,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('No se pudo abrir el documento.'),
            );
          }
          final text = snapshot.data;
          if (text == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              const Text(
                'Borrador académico del prototipo',
                style: TextStyle(color: ShareWayColors.warning, fontSize: 12),
              ),
              const SizedBox(height: 12),
              SelectableText(
                text,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    ),
  );
}
