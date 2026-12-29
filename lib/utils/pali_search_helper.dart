/// Diacritic-insensitive search helpers so learners can type plain ASCII
/// (e.g. `sadhu`, `panna`, `dhamma`, `sati`) and instantly match Roman Pāḷi
/// diacritics (`Sādhu`, `Paññā`, `Dhammaṃ`) as well as Myanmar Pāḷi text.
class PaliSearchHelper {
  PaliSearchHelper._();

  static const Map<String, String> _diacriticFold = {
    'ā': 'a',
    'Ā': 'a',
    'ī': 'i',
    'Ī': 'i',
    'ū': 'u',
    'Ū': 'u',
    'ṃ': 'm',
    'Ṃ': 'm',
    'ṁ': 'm',
    'Ṁ': 'm',
    'ṅ': 'n',
    'Ṅ': 'n',
    'ñ': 'n',
    'Ñ': 'n',
    'ṇ': 'n',
    'Ṇ': 'n',
    'ṭ': 't',
    'Ṭ': 't',
    'ḍ': 'd',
    'Ḍ': 'd',
    'ḷ': 'l',
    'Ḷ': 'l',
    'ś': 's',
    'Ś': 's',
    'ṣ': 's',
    'Ṣ': 's',
    'ṛ': 'r',
    'Ṛ': 'r',
    'ḥ': 'h',
    'Ḥ': 'h',
    'é': 'e',
    'ó': 'o',
  };

  /// Folds Roman Pāḷi diacritics and lowercases for fuzzy matching.
  static String fold(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      buf.write(_diacriticFold[ch] ?? ch.toLowerCase());
    }
    return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Returns true if [candidate] matches [query] either directly or after
  /// folding Roman Pāḷi diacritics. Empty queries always match.
  static bool matches(String candidate, String query) {
    final q = fold(query);
    if (q.isEmpty) return true;
    final c = fold(candidate);
    if (c.contains(q)) return true;
    // Allow matching multi-word queries out of order (e.g. "buddha homage").
    final parts = q.split(' ').where((p) => p.isNotEmpty);
    return parts.isNotEmpty && parts.every(c.contains);
  }

  /// Returns true if any string in [candidates] matches [query].
  static bool matchesAny(Iterable<String> candidates, String query) {
    final q = fold(query);
    if (q.isEmpty) return true;
    final combined = candidates.map(fold).join(' ');
    if (combined.contains(q)) return true;
    final parts = q.split(' ').where((p) => p.isNotEmpty);
    return parts.isNotEmpty && parts.every(combined.contains);
  }
}
