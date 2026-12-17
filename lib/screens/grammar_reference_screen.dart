import 'package:flutter/material.dart';

import '../services/tts_service.dart';
import 'pali_game_arena_screen.dart';

class _CaseRow {
  final String nameMm;
  final String nameEn;
  final String meaningMm;
  final String meaningEn;
  final String sgMm;
  final String sgRoman;
  final String plMm;
  final String plRoman;

  const _CaseRow({
    required this.nameMm,
    required this.nameEn,
    required this.meaningMm,
    required this.meaningEn,
    required this.sgMm,
    required this.sgRoman,
    required this.plMm,
    required this.plRoman,
  });
}

class _VerbRow {
  final String personMm;
  final String personEn;
  final String pronounMm;
  final String pronounRoman;
  final String sgMm;
  final String sgRoman;
  final String plMm;
  final String plRoman;

  const _VerbRow({
    required this.personMm,
    required this.personEn,
    required this.pronounMm,
    required this.pronounRoman,
    required this.sgMm,
    required this.sgRoman,
    required this.plMm,
    required this.plRoman,
  });
}

/// Interactive Quick Pāḷi Grammar & Declension Reference (Noun Cases & Verb Tenses).
class GrammarReferenceScreen extends StatefulWidget {
  final bool isMyanmar;

  const GrammarReferenceScreen({super.key, required this.isMyanmar});

  @override
  State<GrammarReferenceScreen> createState() => _GrammarReferenceScreenState();
}

class _GrammarReferenceScreenState extends State<GrammarReferenceScreen> {
  int _selectedNounGender = 0; // 0: Purisa (M), 1: Kaññā (F), 2: Phala (N)
  int _selectedVerbTense = 0; // 0: Present, 1: Future, 2: Past, 3: Imp, 4: Opt
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    TtsService.stop();
    super.dispose();
  }

  static const _nounTables = <List<_CaseRow>>[
    // 0: Purisa (Masculine -a)
    [
      _CaseRow(
        nameMm: 'ပထမာ (ကတ္တား)',
        nameEn: 'Nominative',
        meaningMm: 'သည် / က',
        meaningEn: 'subject',
        sgMm: 'ပုရိသော',
        sgRoman: 'puriso',
        plMm: 'ပုရိသာ',
        plRoman: 'purisā',
      ),
      _CaseRow(
        nameMm: 'ဒုတိယာ (ကံ)',
        nameEn: 'Accusative',
        meaningMm: 'ကို / သို့',
        meaningEn: 'object / to',
        sgMm: 'ပုရိသံ',
        sgRoman: 'purisaṃ',
        plMm: 'ပုရိသေ',
        plRoman: 'purise',
      ),
      _CaseRow(
        nameMm: 'တတိယာ (ကရိုဏ်း)',
        nameEn: 'Instrumental',
        meaningMm: 'ဖြင့် / နှင့် / ကြောင့်',
        meaningEn: 'by / with',
        sgMm: 'ပုရိသေန',
        sgRoman: 'purisena',
        plMm: 'ပုရိသေဟိ',
        plRoman: 'purisehi',
      ),
      _CaseRow(
        nameMm: 'စတုတ္ထီ (သမ္ပဒါန်)',
        nameEn: 'Dative',
        meaningMm: 'အား / အတွက်',
        meaningEn: 'to / for',
        sgMm: 'ပုရိသဿ',
        sgRoman: 'purisassa',
        plMm: 'ပုရိသာနံ',
        plRoman: 'purisānaṃ',
      ),
      _CaseRow(
        nameMm: 'ပဉ္စမီ (အပါဒါန်)',
        nameEn: 'Ablative',
        meaningMm: 'မှ / ထက်',
        meaningEn: 'from / than',
        sgMm: 'ပုရိသမှာ',
        sgRoman: 'purisamhā',
        plMm: 'ပုရိသေဟိ',
        plRoman: 'purisehi',
      ),
      _CaseRow(
        nameMm: 'ဆဋ္ဌီ (သာမိ)',
        nameEn: 'Genitive',
        meaningMm: '၏ / ရဲ့',
        meaningEn: 'of / ’s',
        sgMm: 'ပုရိသဿ',
        sgRoman: 'purisassa',
        plMm: 'ပုရိသာနံ',
        plRoman: 'purisānaṃ',
      ),
      _CaseRow(
        nameMm: 'သတ္တမီ (ဩကာသ)',
        nameEn: 'Locative',
        meaningMm: '၌ / မှာ / တွင်',
        meaningEn: 'in / on / at',
        sgMm: 'ပုရိသေ / ပုရိသသ္မိံ',
        sgRoman: 'purise / purisasmiṃ',
        plMm: 'ပုရိသေသု',
        plRoman: 'purisesu',
      ),
      _CaseRow(
        nameMm: 'အာလပန (ခေါ်ခြင်း)',
        nameEn: 'Vocative',
        meaningMm: 'အို...',
        meaningEn: 'O...',
        sgMm: 'ပုရိသ',
        sgRoman: 'purisa',
        plMm: 'ပုရိသာ',
        plRoman: 'purisā',
      ),
    ],
    // 1: Kaññā (Feminine -ā)
    [
      _CaseRow(
        nameMm: 'ပထမာ (ကတ္တား)',
        nameEn: 'Nominative',
        meaningMm: 'သည် / က',
        meaningEn: 'subject',
        sgMm: 'ကညာ',
        sgRoman: 'kaññā',
        plMm: 'ကညာယော',
        plRoman: 'kaññāyo',
      ),
      _CaseRow(
        nameMm: 'ဒုတိယာ (ကံ)',
        nameEn: 'Accusative',
        meaningMm: 'ကို / သို့',
        meaningEn: 'object / to',
        sgMm: 'ကညံ',
        sgRoman: 'kaññaṃ',
        plMm: 'ကညာယော',
        plRoman: 'kaññāyo',
      ),
      _CaseRow(
        nameMm: 'တတိယာ (ကရိုဏ်း)',
        nameEn: 'Instrumental',
        meaningMm: 'ဖြင့် / နှင့်',
        meaningEn: 'by / with',
        sgMm: 'ကညာယ',
        sgRoman: 'kaññāya',
        plMm: 'ကညာဟိ',
        plRoman: 'kaññāhi',
      ),
      _CaseRow(
        nameMm: 'စတုတ္ထီ (သမ္ပဒါန်)',
        nameEn: 'Dative',
        meaningMm: 'အား / အတွက်',
        meaningEn: 'to / for',
        sgMm: 'ကညာယ',
        sgRoman: 'kaññāya',
        plMm: 'ကညာနံ',
        plRoman: 'kaññānaṃ',
      ),
      _CaseRow(
        nameMm: 'ပဉ္စမီ (အပါဒါန်)',
        nameEn: 'Ablative',
        meaningMm: 'မှ / ထက်',
        meaningEn: 'from / than',
        sgMm: 'ကညာယ',
        sgRoman: 'kaññāya',
        plMm: 'ကညာဟိ',
        plRoman: 'kaññāhi',
      ),
      _CaseRow(
        nameMm: 'ဆဋ္ဌီ (သာမိ)',
        nameEn: 'Genitive',
        meaningMm: '၏ / ရဲ့',
        meaningEn: 'of / ’s',
        sgMm: 'ကညာယ',
        sgRoman: 'kaññāya',
        plMm: 'ကညာနံ',
        plRoman: 'kaññānaṃ',
      ),
      _CaseRow(
        nameMm: 'သတ္တမီ (ဩကာသ)',
        nameEn: 'Locative',
        meaningMm: '၌ / မှာ / တွင်',
        meaningEn: 'in / on / at',
        sgMm: 'ကညာယံ',
        sgRoman: 'kaññāyaṃ',
        plMm: 'ကညာသု',
        plRoman: 'kaññāsu',
      ),
      _CaseRow(
        nameMm: 'အာလပန (ခေါ်ခြင်း)',
        nameEn: 'Vocative',
        meaningMm: 'အို...',
        meaningEn: 'O...',
        sgMm: 'ကညေ',
        sgRoman: 'kaññe',
        plMm: 'ကညာယော',
        plRoman: 'kaññāyo',
      ),
    ],
    // 2: Phala (Neuter -a)
    [
      _CaseRow(
        nameMm: 'ပထမာ (ကတ္တား)',
        nameEn: 'Nominative',
        meaningMm: 'သည် / က',
        meaningEn: 'subject',
        sgMm: 'ဖလံ',
        sgRoman: 'phalaṃ',
        plMm: 'ဖလာနိ',
        plRoman: 'phalāni',
      ),
      _CaseRow(
        nameMm: 'ဒုတိယာ (ကံ)',
        nameEn: 'Accusative',
        meaningMm: 'ကို / သို့',
        meaningEn: 'object / to',
        sgMm: 'ဖလံ',
        sgRoman: 'phalaṃ',
        plMm: 'ဖလာနိ',
        plRoman: 'phalāni',
      ),
      _CaseRow(
        nameMm: 'တတိယာ (ကရိုဏ်း)',
        nameEn: 'Instrumental',
        meaningMm: 'ဖြင့် / နှင့်',
        meaningEn: 'by / with',
        sgMm: 'ဖလေန',
        sgRoman: 'phalena',
        plMm: 'ဖလေဟိ',
        plRoman: 'phalehi',
      ),
      _CaseRow(
        nameMm: 'စတုတ္ထီ (သမ္ပဒါန်)',
        nameEn: 'Dative',
        meaningMm: 'အား / အတွက်',
        meaningEn: 'to / for',
        sgMm: 'ဖလဿ',
        sgRoman: 'phalassa',
        plMm: 'ဖလာနံ',
        plRoman: 'phalānaṃ',
      ),
      _CaseRow(
        nameMm: 'ပဉ္စမီ (အပါဒါန်)',
        nameEn: 'Ablative',
        meaningMm: 'မှ / ထက်',
        meaningEn: 'from / than',
        sgMm: 'ဖလမှာ',
        sgRoman: 'phalamhā',
        plMm: 'ဖလေဟိ',
        plRoman: 'phalehi',
      ),
      _CaseRow(
        nameMm: 'ဆဋ္ဌီ (သာမိ)',
        nameEn: 'Genitive',
        meaningMm: '၏ / ရဲ့',
        meaningEn: 'of / ’s',
        sgMm: 'ဖလဿ',
        sgRoman: 'phalassa',
        plMm: 'ဖလာနံ',
        plRoman: 'phalānaṃ',
      ),
      _CaseRow(
        nameMm: 'သတ္တမီ (ဩကာသ)',
        nameEn: 'Locative',
        meaningMm: '၌ / မှာ / တွင်',
        meaningEn: 'in / on / at',
        sgMm: 'ဖလေ / ဖလသ္မိံ',
        sgRoman: 'phale / phalasmiṃ',
        plMm: 'ဖလေသု',
        plRoman: 'phalesu',
      ),
      _CaseRow(
        nameMm: 'အာလပန (ခေါ်ခြင်း)',
        nameEn: 'Vocative',
        meaningMm: 'အို...',
        meaningEn: 'O...',
        sgMm: 'ဖလ',
        sgRoman: 'phala',
        plMm: 'ဖလာနိ',
        plRoman: 'phalāni',
      ),
    ],
  ];

  static const _verbTables = <List<_VerbRow>>[
    // 0: Present (Vattamānā)
    [
      _VerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစတိ',
        sgRoman: 'pacati',
        plMm: 'ပစန္တိ',
        plRoman: 'pacanti',
      ),
      _VerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစသိ',
        sgRoman: 'pacasi',
        plMm: 'ပစထ',
        plRoman: 'pacatha',
      ),
      _VerbRow(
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
      _VerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစိဿတိ',
        sgRoman: 'pacissati',
        plMm: 'ပစိဿန္တိ',
        plRoman: 'pacissanti',
      ),
      _VerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစိဿသိ',
        sgRoman: 'pacissasi',
        plMm: 'ပစိဿထ',
        plRoman: 'pacissatha',
      ),
      _VerbRow(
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
      _VerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'အပစိ',
        sgRoman: 'apaci',
        plMm: 'အပစိံသု',
        plRoman: 'apaciṃsu',
      ),
      _VerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'အပစိ',
        sgRoman: 'apaci',
        plMm: 'အပစိတ္ထ',
        plRoman: 'apacittha',
      ),
      _VerbRow(
        personMm: 'ဥတ္တမပုရိသ (ငါ/ငါတို့)',
        personEn: '1st Person (I/We)',
        pronounMm: 'အဟံ / မယံ',
        pronounRoman: 'Ahaṃ / Mayaṃ',
        sgMm: 'အပစိံ',
        sgRoman: 'apaciṃ',
        plMm: 'အပစိမှာ',
        plRoman: 'apacimhā',
      ),
    ],
    // 3: Imperative (Pañcamī)
    [
      _VerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစတု',
        sgRoman: 'pacatu',
        plMm: 'ပစန္တု',
        plRoman: 'pacantu',
      ),
      _VerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစဟိ / ပစ',
        sgRoman: 'pacahi / paca',
        plMm: 'ပစထ',
        plRoman: 'pacatha',
      ),
      _VerbRow(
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
      _VerbRow(
        personMm: 'ပဌမပုရိသ (သူ/သူတို့)',
        personEn: '3rd Person (He/They)',
        pronounMm: 'သော / တေ',
        pronounRoman: 'So / Te',
        sgMm: 'ပစေယျ',
        sgRoman: 'paceyya',
        plMm: 'ပစေယျုံ',
        plRoman: 'paceyyuṃ',
      ),
      _VerbRow(
        personMm: 'မဇ္ဈိမပုရိသ (သင်/သင်တို့)',
        personEn: '2nd Person (You)',
        pronounMm: 'တွံ / တုမှေ',
        pronounRoman: 'Tvaṃ / Tumhe',
        sgMm: 'ပစေယျာသိ',
        sgRoman: 'paceyyāsi',
        plMm: 'ပစေယျာထ',
        plRoman: 'paceyyātha',
      ),
      _VerbRow(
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
      length: 2,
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
                icon: const Icon(Icons.table_chart_outlined),
                text: isMm ? 'နာမ်ဝိဘတ် ၇ ပါး' : 'Noun Cases',
              ),
              Tab(
                icon: const Icon(Icons.directions_run_rounded),
                text: isMm ? 'အာချာတ် ကြိယာ' : 'Verb Tenses',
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
                      ? 'ဝိဘတ်၊ ပုဒ်ပြီး သို့မဟုတ် ကြိယာ ရှာရန်...'
                      : 'Search case, ending, or form...',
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

  Widget _buildNounTab(bool isMm, ColorScheme colors) {
    final allRows = _nounTables[_selectedNounGender];
    final rows = _query.isEmpty
        ? allRows
        : allRows.where((r) {
            return r.nameMm.toLowerCase().contains(_query) ||
                r.nameEn.toLowerCase().contains(_query) ||
                r.meaningMm.toLowerCase().contains(_query) ||
                r.meaningEn.toLowerCase().contains(_query) ||
                r.sgMm.toLowerCase().contains(_query) ||
                r.sgRoman.toLowerCase().contains(_query) ||
                r.plMm.toLowerCase().contains(_query) ||
                r.plRoman.toLowerCase().contains(_query);
          }).toList();
    final genderLabels = isMm
        ? ['ပုရိသ (ပု)', 'ကညာ (ထီ)', 'ဖလ (န)']
        : ['Purisa (M)', 'Kaññā (F)', 'Phala (N)'];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < genderLabels.length; i++)
              ChoiceChip(
                label: Text(genderLabels[i]),
                selected: _selectedNounGender == i,
                onSelected: (_) => setState(() => _selectedNounGender = i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          isMm
              ? 'စကားလုံးကို နှိပ်၍ ပါဠိအသံထွက် နားထောင်နိုင်ပါသည်။'
              : 'Tap any inflected form to hear its Pāḷi pronunciation.',
          style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final row in rows)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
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
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isMm ? row.meaningMm : row.meaningEn,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSecondaryContainer,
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
    final allRows = _verbTables[_selectedVerbTense];
    final rows = _query.isEmpty
        ? allRows
        : allRows.where((r) {
            return r.personMm.toLowerCase().contains(_query) ||
                r.personEn.toLowerCase().contains(_query) ||
                r.pronounMm.toLowerCase().contains(_query) ||
                r.pronounRoman.toLowerCase().contains(_query) ||
                r.sgMm.toLowerCase().contains(_query) ||
                r.sgRoman.toLowerCase().contains(_query) ||
                r.plMm.toLowerCase().contains(_query) ||
                r.plRoman.toLowerCase().contains(_query);
          }).toList();
    final tenseLabels = isMm
        ? [
            'ပစ္စုပ္ပန် (Present)',
            'အနာဂတ် (Future)',
            'အတိတ် (Past)',
            'ပဉ္စမီ (အမိန့်)',
            'သတ္တမီ (...သင့်)',
          ]
        : ['Present', 'Future', 'Past (Aorist)', 'Imperative', 'Optative'];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
        for (final row in rows)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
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
                          label: isMm ? 'ဧကဝုစ် (Sg)' : 'Singular',
                          value: isMm ? row.sgMm : row.sgRoman,
                          speakRoman: row.sgRoman.split('/').first.trim(),
                          colors: colors,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildFormButton(
                          label: isMm ? 'ဗဟုဝုစ် (Pl)' : 'Plural',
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

  Widget _buildFormButton({
    required String label,
    required String value,
    required String speakRoman,
    required ColorScheme colors,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => TtsService.speakPali(speakRoman),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Icon(
                  Icons.volume_up_rounded,
                  size: 16,
                  color: colors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
