import 'package:flutter/material.dart';

enum GrammarLevel {
  basic,
  intermediate,
  advanced;

  String label(bool isMyanmar) {
    switch (this) {
      case GrammarLevel.basic:
        return isMyanmar ? 'အခြေခံ' : 'Basic';
      case GrammarLevel.intermediate:
        return isMyanmar ? 'အလယ်အလတ်' : 'Intermediate';
      case GrammarLevel.advanced:
        return isMyanmar ? 'အဆင့်မြင့်' : 'Advanced';
    }
  }

  String fullTitle(bool isMyanmar) {
    switch (this) {
      case GrammarLevel.basic:
        return isMyanmar
            ? 'အခြေခံအဆင့် — ဝိဘတ်နှင့် ဝါကျတည်ဆောက်ပုံ'
            : 'Basic — Core Endings & Sentence Building';
      case GrammarLevel.intermediate:
        return isMyanmar
            ? 'အလယ်အလတ်အဆင့် — ကိတ်ပုဒ်၊ သန္ဓိနှင့် ဝါကျပြောင်းနည်း'
            : 'Intermediate — Participles, Sandhi & Transformations';
      case GrammarLevel.advanced:
        return isMyanmar
            ? 'အဆင့်မြင့်အဆင့် — သမာသ်၊ ဝါကျရှည်နှင့် သုတ္တန်ဖတ်နည်း'
            : 'Advanced — Compounds, Complex Clauses & Sutta Reading';
    }
  }

  Color accentColor(ColorScheme colors) {
    switch (this) {
      case GrammarLevel.basic:
        return const Color(0xFF1F7A5C);
      case GrammarLevel.intermediate:
        return const Color(0xFFB4690E);
      case GrammarLevel.advanced:
        return const Color(0xFF8C3B5E);
    }
  }
}

/// One row in a color-coded Stem + Ending breakdown table.
class GrammarEndingRow {
  final String labelMm;
  final String labelEn;
  final String ending;
  final String baseStem;
  final String resultMm;
  final String resultRoman;
  final String meaningMm;
  final String meaningEn;

  const GrammarEndingRow({
    required this.labelMm,
    required this.labelEn,
    required this.ending,
    required this.baseStem,
    required this.resultMm,
    required this.resultRoman,
    required this.meaningMm,
    required this.meaningEn,
  });
}

/// A trilingual example sentence with optional grammar breakdown tag.
class GrammarExampleSentence {
  final String paliMm;
  final String paliRoman;
  final String meaningMm;
  final String meaningEn;
  final String? breakdownMm;
  final String? breakdownEn;

  const GrammarExampleSentence({
    required this.paliMm,
    required this.paliRoman,
    required this.meaningMm,
    required this.meaningEn,
    this.breakdownMm,
    this.breakdownEn,
  });
}

/// Interactive mini-quiz question at the end of a lesson.
class GrammarMiniQuiz {
  final String questionMm;
  final String questionEn;
  final List<String> options;
  final int correctIndex;
  final String explanationMm;
  final String explanationEn;

  const GrammarMiniQuiz({
    required this.questionMm,
    required this.questionEn,
    required this.options,
    required this.correctIndex,
    required this.explanationMm,
    required this.explanationEn,
  });
}

/// A complete guided grammar lesson following the modern Stem + Ending method.
class GrammarLesson {
  final String id;
  final GrammarLevel level;
  final int order;
  final String titleMm;
  final String titleEn;
  final String subtitleMm;
  final String subtitleEn;
  final String formulaMm;
  final String formulaEn;
  final String conceptMm;
  final String conceptEn;
  final String endingTableTitleMm;
  final String endingTableTitleEn;
  final List<GrammarEndingRow> endingRows;
  final List<GrammarExampleSentence> examples;
  final String tipMm;
  final String tipEn;
  final List<GrammarMiniQuiz> quizzes;

  const GrammarLesson({
    required this.id,
    required this.level,
    required this.order,
    required this.titleMm,
    required this.titleEn,
    required this.subtitleMm,
    required this.subtitleEn,
    required this.formulaMm,
    required this.formulaEn,
    required this.conceptMm,
    required this.conceptEn,
    required this.endingTableTitleMm,
    required this.endingTableTitleEn,
    required this.endingRows,
    required this.examples,
    required this.tipMm,
    required this.tipEn,
    required this.quizzes,
  });
}
