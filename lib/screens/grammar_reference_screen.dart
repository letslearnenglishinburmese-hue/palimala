import 'package:flutter/material.dart';

import '../data/grammar_course_data.dart';
import '../data/pali_grammar_tables.dart';
import '../services/grammar_course_progress.dart';
import '../services/tts_service.dart';
import 'grammar_lesson_detail_screen.dart';
import 'pali_game_arena_screen.dart';

/// Interactive Pāḷi Grammar & Declension Reference:
/// - Noun Declensions across all 6 Kāranta (အ, အာ, ဣ, ဤ, ဥ, ဦ)
/// - Verb Conjugations by Tense AND by the 8 Kaccāyana Conjugation Groups.
class GrammarReferenceScreen extends StatefulWidget {
  final bool isMyanmar;

  const GrammarReferenceScreen({super.key, required this.isMyanmar});

  @override
  State<GrammarReferenceScreen> createState() => _GrammarReferenceScreenState();
}

class _GrammarReferenceScreenState extends State<GrammarReferenceScreen> {
  GrammarLevel _selectedLevel = GrammarLevel.basic;
  GrammarCourseProgress _courseProgress = const GrammarCourseProgress();
  int _selectedNounIndex = 0; // 0..10 (default: Purisa)
  int _verbViewMode = 0; // 0: By Tense, 1: By 8 Verb Groups
  int _selectedVerbTense = 0; // 0..4
  int _selectedVerbGroup = 0; // 0..7
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadCourseProgress();
  }

  Future<void> _loadCourseProgress() async {
    final loaded = await GrammarCourseProgress.load();
    if (mounted) {
      setState(() => _courseProgress = loaded);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    TtsService.stop();
    super.dispose();
  }

  static const _verbTenseTables = <List<GrammarVerbRow>>[
    // 0: Present (Vattamānā)
    [
      GrammarVerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစတိ',
        sgRoman: 'pacati',
        plMm: 'ပစန္တိ',
        plRoman: 'pacanti',
      ),
      GrammarVerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစသိ',
        sgRoman: 'pacasi',
        plMm: 'ပစထ',
        plRoman: 'pacatha',
      ),
      GrammarVerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'ပစာမိ',
        sgRoman: 'pacāmi',
        plMm: 'ပစာမ',
        plRoman: 'pacāma',
      ),
    ],
    // 1: Future (Bhavissantī)
    [
      GrammarVerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစိဿတိ',
        sgRoman: 'pacissati',
        plMm: 'ပစိဿန္တိ',
        plRoman: 'pacissanti',
      ),
      GrammarVerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစိဿသိ',
        sgRoman: 'pacissasi',
        plMm: 'ပစိဿထ',
        plRoman: 'pacissatha',
      ),
      GrammarVerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'ပစိဿာမိ',
        sgRoman: 'pacissāmi',
        plMm: 'ပစိဿာမ',
        plRoman: 'pacissāma',
      ),
    ],
    // 2: Past / Aorist (Ajjatanī)
    [
      GrammarVerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'အပစိ / ပစိ',
        sgRoman: 'apaci / paci',
        plMm: 'အပစိံသု / ပစိံသု',
        plRoman: 'apaciṃsu / paciṃsu',
      ),
      GrammarVerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'အပစိ / ပစိ',
        sgRoman: 'apaci / paci',
        plMm: 'အပစိတ္ထ / ပစိတ္ထ',
        plRoman: 'apacittha / pacittha',
      ),
      GrammarVerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'အပစိံ / ပစိံ',
        sgRoman: 'apaciṃ / paciṃ',
        plMm: 'အပစိမှာ / ပစိမှာ',
        plRoman: 'apacimhā / pacimhā',
      ),
    ],
    // 3: Imperative (Pañcamī)
    [
      GrammarVerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစတု',
        sgRoman: 'pacatu',
        plMm: 'ပစန္တု',
        plRoman: 'pacantu',
      ),
      GrammarVerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစ / ပစာဟိ',
        sgRoman: 'paca / pacāhi',
        plMm: 'ပစထ',
        plRoman: 'pacatha',
      ),
      GrammarVerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'ပစာမိ',
        sgRoman: 'pacāmi',
        plMm: 'ပစာမ',
        plRoman: 'pacāma',
      ),
    ],
    // 4: Optative (Sattamī)
    [
      GrammarVerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစေယျ',
        sgRoman: 'paceyya',
        plMm: 'ပစေယျုံ',
        plRoman: 'paceyyuṃ',
      ),
      GrammarVerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစေယျာသိ',
        sgRoman: 'paceyyāsi',
        plMm: 'ပစေယျာထ',
        plRoman: 'paceyyātha',
      ),
      GrammarVerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'ပစေယျာမိ',
        sgRoman: 'paceyyāmi',
        plMm: 'ပစေယျာမ',
        plRoman: 'paceyyāma',
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final isMm = widget.isMyanmar;
    final colors = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isMm ? 'ပါဠိသဒ္ဒါ ဇယားများ' : 'Pāḷi Grammar Reference'),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PaliGameArenaScreen(isMyanmar: isMm),
                  ),
                );
              },
              icon: const Icon(Icons.sports_esports_rounded, size: 18),
              label: Text(isMm ? 'လေ့ကျင့်မည်' : 'Drill'),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.school_rounded),
                text: isMm ? 'သင်ခန်းစာ' : 'Lessons',
              ),
              Tab(
                icon: const Icon(Icons.table_chart_outlined),
                text: isMm ? 'နာမ်ဝိဘတ်' : 'Nouns',
              ),
              Tab(
                icon: const Icon(Icons.directions_run_rounded),
                text: isMm ? 'အာချာတ်' : 'Verbs',
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: isMm
                      ? 'သင်ခန်းစာ၊ ကာရန္တ၊ ဝိဘတ် သို့မဟုတ် ကြိယာ ရှာရန်...'
                      : 'Search lesson, stem, case, or verb form...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: colors.surfaceContainerLow,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildLessonsTab(isMm, colors),
                  _buildNounTab(isMm, colors),
                  _buildVerbTab(isMm, colors),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonsTab(bool isMm, ColorScheme colors) {
    final totalAll = kAllGrammarLessons.length;
    final doneAll = kAllGrammarLessons
        .where((l) => _courseProgress.isCompleted(l.id))
        .length;

    final levelLessons = _query.isEmpty
        ? grammarLessonsForLevel(_selectedLevel)
        : kAllGrammarLessons.where((l) {
            return l.titleMm.toLowerCase().contains(_query) ||
                l.titleEn.toLowerCase().contains(_query) ||
                l.subtitleMm.toLowerCase().contains(_query) ||
                l.subtitleEn.toLowerCase().contains(_query) ||
                l.formulaMm.toLowerCase().contains(_query) ||
                l.formulaEn.toLowerCase().contains(_query);
          }).toList();

    final currentLevelAll = grammarLessonsForLevel(_selectedLevel);
    final currentLevelDone = currentLevelAll
        .where((l) => _courseProgress.isCompleted(l.id))
        .length;
    final levelAccent = _selectedLevel.accentColor(colors);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Overall course banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_stories_rounded,
                      size: 19, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isMm
                          ? 'ခေတ်သစ် Ending စနစ် ပါဠိသဒ္ဒါသင်တန်း'
                          : 'Modern Ending-Based Pāḷi Grammar Course',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  Text(
                    '$doneAll / $totalAll',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: totalAll == 0 ? 0 : doneAll / totalAll,
                  minHeight: 7,
                  backgroundColor: colors.surface,
                  color: colors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3-Level Selector
        if (_query.isEmpty) ...[
          Row(
            children: [
              for (final level in GrammarLevel.values)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: level == GrammarLevel.advanced ? 0 : 8,
                    ),
                    child: _buildLevelTabButton(level, isMm, colors),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: levelAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: levelAccent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedLevel.fullTitle(isMm),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: levelAccent,
                    ),
                  ),
                ),
                Text(
                  isMm
                      ? '$currentLevelDone/${currentLevelAll.length} ပြီးစီး'
                      : '$currentLevelDone/${currentLevelAll.length} done',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: levelAccent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        if (levelLessons.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                isMm
                    ? 'ရှာဖွေသော သင်ခန်းစာ မတွေ့ပါ။'
                    : 'No matching grammar lessons found.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final lesson in levelLessons)
            _buildLessonCard(lesson, isMm, colors),
      ],
    );
  }

  Widget _buildLevelTabButton(
    GrammarLevel level,
    bool isMm,
    ColorScheme colors,
  ) {
    final selected = _selectedLevel == level;
    final accent = level.accentColor(colors);
    final lessons = grammarLessonsForLevel(level);
    final done =
        lessons.where((l) => _courseProgress.isCompleted(l.id)).length;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selectedLevel = level),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? accent : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? accent
                : colors.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Column(
          children: [
            Text(
              level.label(isMm),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : colors.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$done/${lessons.length}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Colors.white.withValues(alpha: 0.9)
                    : colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonCard(
    GrammarLesson lesson,
    bool isMm,
    ColorScheme colors,
  ) {
    final completed = _courseProgress.isCompleted(lesson.id);
    final bestScore = _courseProgress.bestScore(lesson.id);
    final accent = lesson.level.accentColor(colors);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: completed
              ? accent.withValues(alpha: 0.45)
              : colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () async {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => GrammarLessonDetailScreen(
                lesson: lesson,
                isMyanmar: isMm,
                initialProgress: _courseProgress,
              ),
            ),
          );
          await _loadCourseProgress();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: completed
                      ? accent
                      : accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: completed
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 20,
                      )
                    : Text(
                        '${lesson.order}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMm ? lesson.titleMm : lesson.titleEn,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isMm ? lesson.subtitleMm : lesson.subtitleEn,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest.withValues(
                              alpha: 0.7,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isMm
                                ? 'လေ့ကျင့်ခန်း ${lesson.quizzes.length} ပုဒ်'
                                : '${lesson.quizzes.length} Quiz Qs',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (bestScore != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isMm
                                  ? 'အမြင့်ဆုံးမှတ် $bestScore/${lesson.quizzes.length}'
                                  : 'Best $bestScore/${lesson.quizzes.length}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNounTab(bool isMm, ColorScheme colors) {
    final paradigm = kNounParadigms[_selectedNounIndex];
    final rows = _query.isEmpty
        ? paradigm.rows
        : paradigm.rows.where((r) {
            return r.nameMm.toLowerCase().contains(_query) ||
                r.nameEn.toLowerCase().contains(_query) ||
                r.meaningMm.toLowerCase().contains(_query) ||
                r.meaningEn.toLowerCase().contains(_query) ||
                r.sgMm.toLowerCase().contains(_query) ||
                r.sgRoman.toLowerCase().contains(_query) ||
                r.plMm.toLowerCase().contains(_query) ||
                r.plRoman.toLowerCase().contains(_query);
          }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          isMm
              ? 'ကာရန္တ ၆ မျိုး (အ၊ အာ၊ ဣ၊ ဤ၊ ဥ၊ ဦ) — နာမ်ဂိုဏ်း ၁၁ ခု'
              : 'All 6 Kāranta (-a, -ā, -i, -ī, -u, -ū) — 11 Noun Paradigms',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < kNounParadigms.length; i++)
              ChoiceChip(
                label: Text(
                  isMm
                      ? kNounParadigms[i].chipLabelMm
                      : kNounParadigms[i].chipLabelEn,
                ),
                selected: _selectedNounIndex == i,
                onSelected: (_) => setState(() => _selectedNounIndex = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.primary.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isMm ? paradigm.karantaMm : paradigm.karantaEn,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isMm ? paradigm.noteMm : paradigm.noteEn,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isMm
              ? 'စကားလုံးကို နှိပ်၍ ပါဠိအသံထွက် နားထောင်နိုင်ပါသည်။'
              : 'Tap any inflected form to hear its Pāḷi pronunciation.',
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                isMm
                    ? 'ရှာဖွေသော ဝိဘတ်ပုံစံ မတွေ့ပါ။'
                    : 'No matching declension forms found.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isMm ? row.nameMm : row.nameEn,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer.withValues(
                              alpha: 0.7,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isMm ? row.meaningMm : row.meaningEn,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildFormButton(
                            label: isMm ? 'ဧကဝုစ် (တစ်ခု)' : 'Singular',
                            value: isMm ? row.sgMm : row.sgRoman,
                            speakRoman: row.sgRoman.split('/').first.trim(),
                            colors: colors,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildFormButton(
                            label: isMm ? 'ဗဟုဝုစ် (အများ)' : 'Plural',
                            value: isMm ? row.plMm : row.plRoman,
                            speakRoman: row.plRoman.split('/').first.trim(),
                            colors: colors,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildVerbTab(bool isMm, ColorScheme colors) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SegmentedButton<int>(
          segments: [
            ButtonSegment<int>(
              value: 0,
              icon: const Icon(Icons.schedule_rounded, size: 17),
              label: Text(isMm ? 'ကာလအလိုက် (၅)' : 'By Tense (5)'),
            ),
            ButtonSegment<int>(
              value: 1,
              icon: const Icon(Icons.category_rounded, size: 17),
              label: Text(isMm ? 'ဓာတ်ဂိုဏ်း (၈)' : 'Verb Groups (8)'),
            ),
          ],
          selected: {_verbViewMode},
          onSelectionChanged: (selection) {
            setState(() => _verbViewMode = selection.first);
          },
        ),
        const SizedBox(height: 12),
        if (_verbViewMode == 0)
          ..._buildVerbByTenseSection(isMm, colors)
        else
          ..._buildVerbByGroupSection(isMm, colors),
      ],
    );
  }

  List<Widget> _buildVerbByTenseSection(bool isMm, ColorScheme colors) {
    final allRows = _verbTenseTables[_selectedVerbTense];
    final rows = _filterVerbRows(allRows);
    final tenseLabels = isMm
        ? [
            'ဝတ္တမာန် (ပစ္စုပ္ပန်)',
            'ဘဝိဿန္တီ (အနာဂတ်)',
            'အဇ္ဇတနီ (အတိတ်)',
            'ပဉ္စမီ (အမိန့်)',
            'သတ္တမီ (...ရာ၏)',
          ]
        : ['Present', 'Future', 'Past (Aorist)', 'Imperative', 'Optative'];

    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < tenseLabels.length; i++)
            ChoiceChip(
              label: Text(tenseLabels[i]),
              selected: _selectedVerbTense == i,
              onSelected: (_) => setState(() => _selectedVerbTense = i),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        isMm
            ? 'ဥပမာကြိယာ — ပစ (ချက်ပြုတ်သည်)။ စကားလုံးကို နှိပ်၍ အသံနားထောင်ပါ။'
            : 'Model verb: paca (to cook). Tap any form to listen.',
        style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      ..._buildVerbRowCards(rows, isMm, colors),
    ];
  }

  List<Widget> _buildVerbByGroupSection(bool isMm, ColorScheme colors) {
    final group = kVerbGroupParadigms[_selectedVerbGroup];
    final rows = _filterVerbRows(group.rows);

    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < kVerbGroupParadigms.length; i++)
            ChoiceChip(
              label: Text(
                isMm
                    ? kVerbGroupParadigms[i].nameMm
                    : kVerbGroupParadigms[i].nameEn,
              ),
              selected: _selectedVerbGroup == i,
              onSelected: (_) => setState(() => _selectedVerbGroup = i),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.secondaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colors.secondary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isMm ? group.nameMm : group.nameEn,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: colors.primary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isMm ? group.signMm : group.signEn,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isMm
                  ? 'နမူနာဓာတ် — ${group.rootMm}'
                  : 'Model root — ${group.rootEn}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isMm ? group.ruleMm : group.ruleEn,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      ..._buildVerbRowCards(rows, isMm, colors),
      const SizedBox(height: 6),
      Text(
        isMm
            ? 'ဤဂိုဏ်းဝင် အသုံးများသော ကြိယာများ (နှိပ်၍ အသံနားထောင်ပါ)'
            : 'Common verbs in this group (tap to listen)',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: colors.primary,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final ex in group.examples)
            ActionChip(
              avatar: Icon(
                Icons.volume_up_rounded,
                size: 16,
                color: colors.primary,
              ),
              label: Text(
                isMm
                    ? '${ex.paliMm} (${ex.meaningMm})'
                    : '${ex.paliRoman} (${ex.meaningEn})',
                style: const TextStyle(fontSize: 12.5),
              ),
              onPressed: () => TtsService.speakPali(ex.paliRoman),
            ),
        ],
      ),
    ];
  }

  List<GrammarVerbRow> _filterVerbRows(List<GrammarVerbRow> allRows) {
    if (_query.isEmpty) return allRows;
    return allRows.where((r) {
      return r.personMm.toLowerCase().contains(_query) ||
          r.personEn.toLowerCase().contains(_query) ||
          r.pronounMm.toLowerCase().contains(_query) ||
          r.pronounRoman.toLowerCase().contains(_query) ||
          r.sgMm.toLowerCase().contains(_query) ||
          r.sgRoman.toLowerCase().contains(_query) ||
          r.plMm.toLowerCase().contains(_query) ||
          r.plRoman.toLowerCase().contains(_query);
    }).toList();
  }

  List<Widget> _buildVerbRowCards(
    List<GrammarVerbRow> rows,
    bool isMm,
    ColorScheme colors,
  ) {
    if (rows.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              isMm
                  ? 'ရှာဖွေသော ကြိယာပုံစံ မတွေ့ပါ။'
                  : 'No matching verb forms found.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
        ),
      ];
    }
    return [
      for (final row in rows)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isMm ? row.personMm : row.personEn,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    Text(
                      isMm ? row.pronounMm : row.pronounRoman,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildFormButton(
                        label: isMm ? 'ဧကဝုစ် (တစ်ခု)' : 'Singular',
                        value: isMm ? row.sgMm : row.sgRoman,
                        speakRoman: row.sgRoman.split('/').first.trim(),
                        colors: colors,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildFormButton(
                        label: isMm ? 'ဗဟုဝုစ် (အများ)' : 'Plural',
                        value: isMm ? row.plMm : row.plRoman,
                        speakRoman: row.plRoman.split('/').first.trim(),
                        colors: colors,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _buildFormButton({
    required String label,
    required String value,
    required String speakRoman,
    required ColorScheme colors,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => TtsService.speakPali(speakRoman),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.volume_up_rounded, size: 18, color: colors.primary),
          ],
        ),
      ),
    );
  }
}
