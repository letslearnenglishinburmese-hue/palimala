import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palimala/data/grammar_course_data.dart';
import 'package:palimala/screens/grammar_reference_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Grammar course data integrity across all 3 levels', () {
    expect(kBasicGrammarLessons.length, 10);
    expect(kIntermediateGrammarLessons.length, 9);
    expect(kAdvancedGrammarLessons.length, 7);
    expect(kAllGrammarLessons.length, 26);

    final ids = <String>{};
    for (final lesson in kAllGrammarLessons) {
      expect(ids.add(lesson.id), isTrue, reason: 'Duplicate id: ${lesson.id}');
      expect(lesson.titleMm.trim(), isNotEmpty);
      expect(lesson.titleEn.trim(), isNotEmpty);
      expect(lesson.conceptMm.trim(), isNotEmpty);
      expect(lesson.conceptEn.trim(), isNotEmpty);
      expect(lesson.endingRows, isNotEmpty);
      expect(lesson.examples, isNotEmpty);
      expect(lesson.quizzes.length, greaterThanOrEqualTo(2));

      for (final quiz in lesson.quizzes) {
        expect(quiz.options.length, greaterThanOrEqualTo(2));
        expect(
          quiz.correctIndex,
          inInclusiveRange(0, quiz.options.length - 1),
          reason: 'Invalid correctIndex in ${lesson.id}',
        );
      }
    }
  });

  testWidgets('GrammarReferenceScreen shows Lessons as 1st tab & navigates', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(
      const MaterialApp(
        home: GrammarReferenceScreen(isMyanmar: true),
      ),
    );
    await tester.pumpAndSettle();

    // Verify 3 tabs with Lessons first.
    expect(find.text('သင်ခန်းစာ'), findsOneWidget);
    expect(find.text('နာမ်ဝိဘတ်'), findsOneWidget);
    expect(find.text('အာချာတ်'), findsOneWidget);

    // Verify 3 levels appear.
    expect(find.text('အခြေခံ'), findsOneWidget);
    expect(find.text('အလယ်အလတ်'), findsOneWidget);
    expect(find.text('အဆင့်မြင့်'), findsOneWidget);

    // Switch to Intermediate and verify first Intermediate lesson shows.
    await tester.tap(find.text('အလယ်အလတ်'));
    await tester.pumpAndSettle();
    expect(find.text(kIntermediateGrammarLessons.first.titleMm), findsOneWidget);

    // Switch to Advanced and open Lesson 1.
    await tester.tap(find.text('အဆင့်မြင့်'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kAdvancedGrammarLessons.first.titleMm));
    await tester.pumpAndSettle();

    // Verify lesson detail renders concept & formula.
    expect(find.text('သဘောတရား အနှစ်ချုပ်'), findsOneWidget);
  });
}
