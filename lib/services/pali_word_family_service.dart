import '../app_data.dart';
import '../utils/pali_search_helper.dart';

/// Finds related Pāḷi words sharing a common stem or prefixed root across all
/// loaded categories (e.g., `gacchati` ↔ `āgacchati`, `nigacchati`, `gamu`).
class PaliWordFamilyService {
  PaliWordFamilyService._();

  static const List<String> _commonPrefixes = [
    'abhi',
    'adhi',
    'pari',
    'pati',
    'paṭi',
    'sam',
    'upa',
    'ava',
    'anu',
    'apa',
    'ni',
    'vi',
    'pa',
    'su',
    'du',
    'aa',
    'a',
    'o',
    'u',
  ];

  static String _extractStem(String roman) {
    final primary = roman
        .split(RegExp(r'[/,;(]'))
        .first
        .trim()
        .split(RegExp(r'\s+'))
        .first;
    var stem = PaliSearchHelper.fold(primary).replaceAll(RegExp(r'[^a-z]'), '');
    for (final p in _commonPrefixes) {
      if (stem.startsWith(p) && stem.length - p.length >= 4) {
        stem = stem.substring(p.length);
        break;
      }
    }
    // Strip frequent Pāḷi inflection endings for root matching.
    for (final suffix in const [
      'ati',
      'eti',
      'oti',
      'anti',
      'enti',
      'ana',
      'anta',
      'ita',
      'aka',
      'iya',
      'am',
      'a',
      'o',
      'i',
      'u',
    ]) {
      if (stem.endsWith(suffix) && stem.length - suffix.length >= 3) {
        stem = stem.substring(0, stem.length - suffix.length);
        break;
      }
    }
    return stem;
  }

  /// Returns up to [limit] related [VocabItem]s from [categories].
  static List<VocabItem> findRelatedWords(
    VocabItem target,
    List<MainCategory> categories, {
    int limit = 8,
  }) {
    final targetFold = PaliSearchHelper.fold(target.paliRoman);
    final targetStem = _extractStem(target.paliRoman);
    if (targetStem.length < 3) return const [];

    final seen = <String>{targetFold};
    final results = <VocabItem>[];

    for (final cat in categories) {
      for (final sub in cat.subCategories) {
        final list = sub.vocabList ?? const <VocabItem>[];
        for (final w in list) {
          final wFold = PaliSearchHelper.fold(w.paliRoman);
          if (wFold.isEmpty || seen.contains(wFold)) continue;
          final wStem = _extractStem(w.paliRoman);
          if (wStem.length < 3) continue;
          final sharesRoot =
              wStem == targetStem ||
              (targetStem.length >= 4 && wStem.startsWith(targetStem)) ||
              (wStem.length >= 4 && targetStem.startsWith(wStem)) ||
              (targetStem.length >= 4 && wFold.contains(targetStem));
          if (sharesRoot) {
            seen.add(wFold);
            results.add(w);
            if (results.length >= limit) return results;
          }
        }
      }
    }
    return results;
  }
}
