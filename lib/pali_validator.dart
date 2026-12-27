/// Fast, offline Pāḷi language validator for Pāḷi-only Posts and Chat rooms.
///
/// Accepts both Myanmar-script Pāḷi and Roman-script Pāḷi while rejecting
/// everyday Burmese (which uses visarga `း`, aukmyit `့`, ai `ဲ`,
/// standalone asat `်`, and Burmese abbreviations `၌ ၍ ၎ ၏`), English prose,
/// and unrelated scripts. Medial `ှ` (ha-hto) is allowed because valid
/// Myanmar-script Pāḷi words such as `တဏှာ`, `တုမှေ`, and `ဗြဟ္မာ` use it.
class PaliValidationResult {
  final bool isValid;
  final String reasonMm;
  final String reasonEn;

  const PaliValidationResult.valid()
      : isValid = true,
        reasonMm = '',
        reasonEn = '';

  const PaliValidationResult.invalid({
    required this.reasonMm,
    required this.reasonEn,
  }) : isValid = false;
}

class PaliLanguageValidator {
  PaliLanguageValidator._();

  // Burmese-only characters that never appear in pure Myanmar-script Pāḷi:
  // ဲ (U+1032), ့ (U+1037), း (U+1038), ၌ ၍ ၎ ၏ (U+104C-U+104F).
  // Note: ှ (U+103E) is valid in Myanmar-script Pāḷi (e.g. တဏှာ, တုမှေ, ဗြဟ္မာ).
  static final RegExp _burmeseOnlyMarks = RegExp(
    r'[\u1032\u1037\u1038\u104C-\u104F]',
  );

  // Myanmar Pāḷi letter range (consonants, independent vowels, vowel signs,
  // virama, kinzi, anusvara).
  static final RegExp _myanmarLetter = RegExp(r'[\u1000-\u102A]');

  // Latin letters including Pāḷi diacritics.
  static final RegExp _latinLetter = RegExp(
    r'[A-Za-zĀāĪīŪūṀṁṂṃṄṅÑñṬṭḌḍṆṇḶḷ]',
  );

  // Latin letters that NEVER exist in Roman Pāḷi.
  static final RegExp _nonPaliLatinLetters = RegExp(r'[fqwxzFQWXZ]');

  // Common English words that clearly indicate non-Pāḷi English prose.
  static const Set<String> _englishStopWords = {
    'hello',
    'hey',
    'thanks',
    'thank',
    'please',
    'sorry',
    'good',
    'morning',
    'evening',
    'night',
    'how',
    'are',
    'you',
    'your',
    'yours',
    'what',
    'where',
    'when',
    'why',
    'who',
    'which',
    'the',
    'is',
    'am',
    'was',
    'were',
    'be',
    'been',
    'being',
    'have',
    'has',
    'had',
    'will',
    'would',
    'shall',
    'should',
    'can',
    'could',
    'may',
    'might',
    'must',
    'this',
    'that',
    'these',
    'those',
    'with',
    'from',
    'about',
    'into',
    'not',
    'but',
    'and',
    'for',
    'yes',
    'ok',
    'okay',
    'my',
    'we',
    'our',
    'they',
    'them',
    'their',
    'him',
    'his',
    'she',
    'her',
    'it',
    'its',
    'do',
    'does',
    'did',
    'done',
    'like',
    'love',
    'very',
    'much',
    'here',
    'there',
    'today',
    'tomorrow',
    'yesterday',
    'friend',
    'friends',
    'message',
    'post',
    'group',
    'room',
    'chat',
    'english',
    'myanmar',
    'burmese',
    'welcome',
    'everyone',
    'help',
    'question',
    'answer',
    'study',
    'learn',
    'learning',
    'speak',
    'read',
    'write',
  };

  // Unrelated non-Myanmar, non-Latin scripts (CJK, Thai, Lao, Khmer, Indic,
  // Arabic, Cyrillic, Greek, Hebrew, etc.).
  static final RegExp _unsupportedScripts = RegExp(
    r'[\u0370-\u03FF\u0400-\u04FF\u0590-\u05FF\u0600-\u06FF\u0900-\u0DFF\u0E00-\u0EFF\u1780-\u17FF\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]',
  );

  /// Checks whether [text] contains any standalone Burmese asat (`်`, U+103A)
  /// that is NOT part of a valid Pāḷi kinzi (`င + ် + ္`).
  static bool _hasNonKinziAsat(String text) {
    final units = text.codeUnits;
    for (var i = 0; i < units.length; i++) {
      if (units[i] == 0x103A) {
        final precededByNga = i > 0 && units[i - 1] == 0x1004;
        final followedByVirama = i + 1 < units.length && units[i + 1] == 0x1039;
        if (!(precededByNga && followedByVirama)) {
          return true;
        }
      }
    }
    return false;
  }

  static PaliValidationResult validate(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) {
      return const PaliValidationResult.invalid(
        reasonMm: 'ပါဠိစာသား ရေးသားပါ။',
        reasonEn: 'Please enter a Pāḷi message.',
      );
    }

    if (_unsupportedScripts.hasMatch(text)) {
      return const PaliValidationResult.invalid(
        reasonMm: 'ပါဠိဘာသာ (မြန်မာပါဠိ သို့မဟုတ် ရိုမာန်ပါဠိ) ဖြင့်သာ ရေးသားပါ။',
        reasonEn: 'Please write in Pāḷi only (Myanmar or Roman Pāḷi script).',
      );
    }

    final hasMyanmar = _myanmarLetter.hasMatch(text);
    final hasLatin = _latinLetter.hasMatch(text);

    if (!hasMyanmar && !hasLatin) {
      return const PaliValidationResult.invalid(
        reasonMm: 'ပါဠိစကားလုံး ပါဝင်အောင် ရေးသားပါ။',
        reasonEn: 'Please include Pāḷi words in your text.',
      );
    }

    if (hasMyanmar) {
      if (_burmeseOnlyMarks.hasMatch(text) || _hasNonKinziAsat(text)) {
        return const PaliValidationResult.invalid(
          reasonMm:
              'မြန်မာစာ အသတ်/ဝစ္စပေါက်/အောက်မြစ် ပါဝင်နေပါသည်။ ပါဠိဘာသာဖြင့်သာ ရေးသားပါ။ (ဥပမာ - မင်္ဂလံ ဟောတု။)',
          reasonEn:
              'Burmese-only spelling marks detected. Please write in pure Pāḷi only (e.g. Maṅgalaṃ hotu.).',
        );
      }
    }

    if (hasLatin) {
      if (_nonPaliLatinLetters.hasMatch(text)) {
        return const PaliValidationResult.invalid(
          reasonMm:
              'ပါဠိဘာသာတွင် မပါဝင်သော အင်္ဂလိပ်အက္ခရာ (f, q, w, x, z) ပါဝင်နေပါသည်။ ပါဠိဖြင့်သာ ရေးသားပါ။',
          reasonEn:
              'Non-Pāḷi Latin letters (f, q, w, x, z) detected. Please write in Pāḷi only.',
        );
      }

      final tokens = text
          .toLowerCase()
          .split(RegExp(r'[^a-zāīūṁṃṅñṭḍṇḷ]+'))
          .where((t) => t.isNotEmpty)
          .toList();
      for (final token in tokens) {
        if (_englishStopWords.contains(token)) {
          return const PaliValidationResult.invalid(
            reasonMm:
                'အင်္ဂလိပ်စကားလုံး ပါဝင်နေပါသည်။ ပါဠိဘာသာဖြင့်သာ ရေးသားပါ။ (ဥပမာ - Kacci te khamanīyaṃ?)',
            reasonEn:
                'English words detected. Please write in Pāḷi only (e.g. Kacci te khamanīyaṃ?).',
          );
        }
      }
    }

    return const PaliValidationResult.valid();
  }
}
