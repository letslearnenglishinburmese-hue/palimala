import '../models/grammar_course_models.dart';
import 'grammar_course_advanced.dart';
import 'grammar_course_basic.dart';
import 'grammar_course_intermediate.dart';

export '../models/grammar_course_models.dart';
export 'grammar_course_advanced.dart';
export 'grammar_course_basic.dart';
export 'grammar_course_intermediate.dart';

/// All 26 structured modern Pāḷi Grammar lessons across 3 levels.
const List<GrammarLesson> kAllGrammarLessons = [
  ...kBasicGrammarLessons,
  ...kIntermediateGrammarLessons,
  ...kAdvancedGrammarLessons,
];

List<GrammarLesson> grammarLessonsForLevel(GrammarLevel level) {
  switch (level) {
    case GrammarLevel.basic:
      return kBasicGrammarLessons;
    case GrammarLevel.intermediate:
      return kIntermediateGrammarLessons;
    case GrammarLevel.advanced:
      return kAdvancedGrammarLessons;
  }
}
