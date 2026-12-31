import 'package:flutter/material.dart';

import '../app_data.dart';
import '../main.dart' show AppLanguage;
import '../services/learning_stats_service.dart';
import '../widgets/language_mode_switcher.dart';
import 'detail_content_screen.dart';
import 'gatha_practice_hub_screen.dart';

// SubCategory Grid Screen
class SubCategoryScreen extends StatefulWidget {
  final MainCategory category;
  final AppLanguage currentLang;
  final VoidCallback onLanguageToggle;
  final Set<String> savedWords;
  final ValueChanged<VocabItem> onSavedWordToggle;
  final String? levelFilter;
  final String? titleOverride;

  const SubCategoryScreen({
    super.key,
    required this.category,
    required this.currentLang,
    required this.onLanguageToggle,
    required this.savedWords,
    required this.onSavedWordToggle,
    this.levelFilter,
    this.titleOverride,
  });

  @override
  State<SubCategoryScreen> createState() => _SubCategoryScreenState();
}

class _SubCategoryScreenState extends State<SubCategoryScreen> {
  late AppLanguage _currentLang;

  @override
  void initState() {
    super.initState();
    _currentLang = widget.currentLang;
  }

  void _toggleLanguage() {
    setState(() {
      _currentLang = _currentLang == AppLanguage.myanmar
          ? AppLanguage.english
          : AppLanguage.myanmar;
    });
    widget.onLanguageToggle();
  }

  IconData _iconForSubCategory(SubCategory subCat) {
    final text = subCat.titleEn.toLowerCase();
    final catId = widget.category.id;

    // 1. Verbs
    if (catId == 'verbs') {
      if (text.contains('academic') || text.contains('learning')) {
        return Icons.school_rounded;
      }
      if (text.contains('emotional')) return Icons.mood_rounded;
      if (text.contains('travel')) return Icons.directions_walk_rounded;
      if (text.contains('cooking') || text.contains('kitchen')) {
        return Icons.soup_kitchen_rounded;
      }
      if (text.contains('daily life')) return Icons.today_rounded;
      if (text.contains('communication')) {
        return Icons.chat_bubble_outline_rounded;
      }
      if (text.contains('physical') || text.contains('gesture')) {
        return Icons.accessibility_new_rounded;
      }
      if (text.contains('governance') || text.contains('conflict')) {
        return Icons.gavel_rounded;
      }
      if (text.contains('religious') || text.contains('spiritual')) {
        return Icons.self_improvement_rounded;
      }
      if (text.contains('commerce') || text.contains('trade')) {
        return Icons.storefront_rounded;
      }
      if (text.contains('cognition') || text.contains('thinking')) {
        return Icons.psychology_rounded;
      }
      if (text.contains('possession') || text.contains('giving')) {
        return Icons.volunteer_activism_rounded;
      }
      if (text.contains('natural')) return Icons.thunderstorm_rounded;
      if (text.contains('cleaning') || text.contains('maintenance')) {
        return Icons.cleaning_services_rounded;
      }
      if (text.contains('change') || text.contains('becoming')) {
        return Icons.autorenew_rounded;
      }
      if (text.contains('eating') || text.contains('drinking')) {
        return Icons.restaurant_rounded;
      }
      if (text.contains('living') || text.contains('resting')) {
        return Icons.bed_rounded;
      }
      if (text.contains('creation') || text.contains('production')) {
        return Icons.construction_rounded;
      }
      return Icons.directions_run_rounded;
    }

    // 2. Dialogues
    if (subCat.dialogueList != null || catId == 'dialogues') {
      if (text.contains('shopping')) return Icons.shopping_bag_rounded;
      if (text.contains('classroom') || text.contains('school')) {
        return Icons.school_rounded;
      }
      if (text.contains('travel')) return Icons.luggage_rounded;
      if (text.contains('greeting') || text.contains('introduction')) {
        return Icons.waving_hand_rounded;
      }
      if (text.contains('monastery') || text.contains('monk')) {
        return Icons.temple_buddhist_rounded;
      }
      if (text.contains('health') || text.contains('clinic')) {
        return Icons.local_hospital_rounded;
      }
      if (text.contains('restaurant') || text.contains('dining')) {
        return Icons.restaurant_menu_rounded;
      }
      if (text.contains('phone')) return Icons.phone_in_talk_rounded;
      return Icons.forum_rounded;
    }

    // 3. Stories
    if (subCat.story != null || catId == 'pali_stories') {
      if (text.contains('farmer')) return Icons.agriculture_rounded;
      if (text.contains('lion') || text.contains('mouse')) {
        return Icons.pets_rounded;
      }
      if (text.contains('friend')) return Icons.handshake_rounded;
      if (text.contains('crow')) return Icons.water_drop_rounded;
      if (text.contains('hare')) return Icons.nights_stay_rounded;
      if (text.contains('parrot')) return Icons.flutter_dash_rounded;
      if (text.contains('son')) return Icons.volunteer_activism_rounded;
      return Icons.auto_stories_rounded;
    }

    // 4. Conversation Patterns
    if (catId == 'conversation_patterns') {
      if (text.contains('able') || text.contains('can')) {
        return Icons.check_circle_outline_rounded;
      }
      if (text.contains('want') || text.contains('desire')) {
        return Icons.favorite_outline_rounded;
      }
      if (text.contains('should') || text.contains('ought')) {
        return Icons.rule_rounded;
      }
      if (text.contains('prohibition') || text.contains('do not...')) {
        return Icons.do_not_disturb_on_outlined;
      }
      if (text.contains('there is') || text.contains('have')) {
        return Icons.inventory_2_outlined;
      }
      if (text.contains('after doing') || text.contains('having done')) {
        return Icons.timeline_rounded;
      }
      if (text.contains('conditional') || text.contains('if...')) {
        return Icons.alt_route_rounded;
      }
      if (text.contains('because') || text.contains('cause')) {
        return Icons.compare_arrows_rounded;
      }
      if (text.contains('question') || text.contains('what / where')) {
        return Icons.help_outline_rounded;
      }
      if (text.contains('purpose') || text.contains('in order to')) {
        return Icons.flag_outlined;
      }
      if (text.contains('negative')) return Icons.block_rounded;
      if (text.contains('polite') || text.contains('request')) {
        return Icons.front_hand_outlined;
      }
      return Icons.record_voice_over_rounded;
    }

    // 5. Pronouns
    if (catId == 'pronouns') {
      if (text.contains('personal')) return Icons.person_rounded;
      if (text.contains('demonstrative') || text.contains('relative')) {
        return Icons.touch_app_rounded;
      }
      if (text.contains('interrogative') || text.contains('indefinite')) {
        return Icons.help_outline_rounded;
      }
      return Icons.groups_rounded;
    }

    // 6. Prefixes & Sentence Writing parts
    if (catId == 'prefixes' || catId == 'pali_sentence_writing') {
      if (text.contains('part 1') || text.contains('part one')) {
        return Icons.looks_one_rounded;
      }
      if (text.contains('part 2') || text.contains('part two')) {
        return Icons.looks_two_rounded;
      }
      if (text.contains('part 3') || text.contains('part three')) {
        return Icons.looks_3_rounded;
      }
      return catId == 'prefixes'
          ? Icons.extension_rounded
          : Icons.edit_note_rounded;
    }

    // 7. Proverbs & Gāthā Composition
    if (catId == 'pali_proverbs') {
      if (text.contains('dhammapada')) return Icons.temple_buddhist_rounded;
      if (text.contains('lokan')) return Icons.format_quote_rounded;
      return Icons.auto_awesome_rounded;
    }

    if (catId == 'pali_gatha_composition') {
      if (text.contains('lahu') || text.contains('garu')) {
        return Icons.graphic_eq_rounded;
      }
      if (text.contains('gaṇa') || text.contains('gana')) {
        return Icons.grid_view_rounded;
      }
      if (text.contains('yati') || text.contains('caesura')) {
        return Icons.rule_rounded;
      }
      return Icons.history_edu_rounded;
    }

    // 8. Everyday Phrases
    if (catId == 'everyday_phrases') {
      if (text.contains('greeting') || text.contains('courtesy')) {
        return Icons.waving_hand_rounded;
      }
      if (text.contains('expression')) return Icons.chat_rounded;
      if (text.contains('request') || text.contains('assistance')) {
        return Icons.handshake_rounded;
      }
      if (text.contains('question') || text.contains('inquir')) {
        return Icons.help_outline_rounded;
      }
      if (text.contains('time') || text.contains('schedule')) {
        return Icons.schedule_rounded;
      }
      if (text.contains('monastery') || text.contains('dhamma')) {
        return Icons.self_improvement_rounded;
      }
      if (text.contains('travel') || text.contains('direction')) {
        return Icons.directions_rounded;
      }
      if (text.contains('food') || text.contains('health')) {
        return Icons.restaurant_rounded;
      }
      return Icons.record_voice_over_rounded;
    }

    // 9. Adjectives, Adverbs, Particles
    if (catId == 'adjectives') {
      if (text.contains('quantit')) return Icons.balance_rounded;
      if (text.contains('numeral')) return Icons.pin_rounded;
      if (text.contains('qualit')) return Icons.star_outline_rounded;
      if (text.contains('color')) return Icons.palette_rounded;
      if (text.contains('character') || text.contains('moral')) {
        return Icons.volunteer_activism_rounded;
      }
      if (text.contains('size') || text.contains('shape') || text.contains('spatial')) {
        return Icons.straighten_rounded;
      }
      if (text.contains('taste') || text.contains('texture') || text.contains('sensory')) {
        return Icons.restaurant_menu_rounded;
      }
      if (text.contains('comparative') || text.contains('superlative')) {
        return Icons.trending_up_rounded;
      }
      if (text.contains('state') || text.contains('emotion')) {
        return Icons.mood_rounded;
      }
      return Icons.auto_awesome_rounded;
    }
    if (catId == 'adverbs') {
      if (text.contains('manner')) return Icons.tune_rounded;
      if (text.contains('degree') || text.contains('quantity')) {
        return Icons.equalizer_rounded;
      }
      if (text.contains('time')) return Icons.schedule_rounded;
      if (text.contains('distance') || text.contains('extent')) {
        return Icons.straighten_rounded;
      }
      if (text.contains('result') || text.contains('effect')) {
        return Icons.trending_flat_rounded;
      }
      if (text.contains('mental') || text.contains('attitude')) {
        return Icons.psychology_rounded;
      }
      if (text.contains('place') || text.contains('direction')) {
        return Icons.explore_rounded;
      }
      if (text.contains('frequency') || text.contains('order')) {
        return Icons.repeat_rounded;
      }
      if (text.contains('speech') || text.contains('sound')) {
        return Icons.record_voice_over_rounded;
      }
      if (text.contains('reason') || text.contains('companionship')) {
        return Icons.group_rounded;
      }
      return Icons.speed_rounded;
    }
    if (catId == 'particles') {
      if (text.contains('time')) return Icons.schedule_rounded;
      if (text.contains('manner')) return Icons.tune_rounded;
      if (text.contains('place')) return Icons.place_rounded;
      if (text.contains('causal')) return Icons.compare_arrows_rounded;
      if (text.contains('doubt')) return Icons.help_outline_rounded;
      if (text.contains('quantity') || text.contains('degree')) {
        return Icons.equalizer_rounded;
      }
      if (text.contains('conjunction')) return Icons.link_rounded;
      return Icons.hub_rounded;
    }

    // 10. Nouns (including all 25 subcategories)
    if (text.contains('relatives') || text.contains('family')) {
      return Icons.family_restroom_rounded;
    }
    if (text.contains('color')) return Icons.palette_rounded;
    if (text.contains('classroom') || text.contains('school')) {
      return Icons.school_rounded;
    }
    if (text.contains('aquatic')) return Icons.water_rounded;
    if (text.contains('land') || text.contains('animal')) {
      return Icons.pets_rounded;
    }
    if (text.contains('bird') || text.contains('flying')) {
      return Icons.flutter_dash_rounded;
    }
    if (text.contains('apparel') ||
        text.contains('cloth') ||
        text.contains('accessor')) {
      return Icons.checkroom_rounded;
    }
    if (text.contains('food') || text.contains('drink')) {
      return Icons.restaurant_rounded;
    }
    if (text.contains('fruit')) return Icons.eco_rounded;
    if (text.contains('tree') || text.contains('plant')) {
      return Icons.park_rounded;
    }
    if (text.contains('body')) return Icons.accessibility_new_rounded;
    if (text.contains('household')) return Icons.kitchen_rounded;
    if (text.contains('weather') || text.contains('nature')) {
      return Icons.wb_sunny_rounded;
    }
    if (text.contains('place') ||
        text.contains('town') ||
        text.contains('village')) {
      return Icons.location_city_rounded;
    }
    if (text.contains('month')) return Icons.calendar_month_rounded;
    if (text.contains('time') || text.contains('duration')) {
      return Icons.schedule_rounded;
    }
    if (text.contains('day') || text.contains('week')) {
      return Icons.calendar_today_rounded;
    }
    if (text.contains('season')) return Icons.ac_unit_rounded;
    if (text.contains('occupation') || text.contains('people')) {
      return Icons.work_outline_rounded;
    }
    if (text.contains('disease')) return Icons.medical_services_outlined;
    if (text.contains('house')) return Icons.home_outlined;
    if (text.contains('furniture')) return Icons.chair_rounded;
    if (text.contains('monastic') || text.contains('buddhist')) {
      return Icons.temple_buddhist_rounded;
    }
    if (text.contains('transportation') || text.contains('vehicle')) {
      return Icons.directions_bus_rounded;
    }
    if (text.contains('emotion') || text.contains('mental')) {
      return Icons.self_improvement_rounded;
    }
    return widget.category.icon;
  }

  @override
  Widget build(BuildContext context) {
    final isMm = _currentLang == AppLanguage.myanmar;
    final colors = Theme.of(context).colorScheme;

    final showPatternLevels =
        (widget.category.id == 'conversation_patterns' ||
            widget.category.id == 'pali_sentence_writing' ||
            widget.category.id == 'pali_gatha_composition') &&
        widget.levelFilter == null &&
        widget.category.subCategories.isNotEmpty;
    final visibleSubCategories = widget.levelFilter == null
        ? widget.category.subCategories
        : widget.category.subCategories
              .where((s) => (s.level ?? 'beginner') == widget.levelFilter)
              .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.titleOverride ??
              (isMm ? widget.category.titleMm : widget.category.titleEn),
        ),
        actions: [
          if (widget.category.id == 'pali_gatha_composition')
            IconButton(
              key: const Key('gatha_hub_appbar_action'),
              tooltip: isMm
                  ? 'ဂါထာစီ ဂိမ်းနှင့် လေ့ကျင့်ခန်း'
                  : 'Gāthā Practice & Games',
              icon: const Icon(Icons.sports_esports_rounded),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GathaPracticeHubScreen(
                      currentLang: _currentLang,
                      onLanguageToggle: _toggleLanguage,
                    ),
                  ),
                );
              },
            ),
          LanguageModeSwitcher(
            currentLang: _currentLang,
            onLanguageToggle: _toggleLanguage,
          ),
        ],
      ),
      body: showPatternLevels
          ? _buildConversationPatternLevels(context, colors, isMm)
          : visibleSubCategories.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 48,
                      color: colors.secondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.levelFilter != null
                          ? (isMm
                                ? 'ဤအဆင့်အတွက် သင်ခန်းစာများ မကြာမီ ထည့်သွင်းပါမည်။'
                                : 'Lessons for this level are coming soon.')
                          : (isMm
                                ? 'ဤအမျိုးအစားတွင် သင်ခန်းစာ မရှိသေးပါ။'
                                : 'No lessons in this category yet.'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            )
          : ValueListenableBuilder<int>(
              valueListenable: LearningStatsService.statsRevision,
              builder: (context, _, _) {
                return FutureBuilder<Set<String>>(
                  future: LearningStatsService.getMasteredWordKeys(),
                  builder: (context, snapshot) {
                    final masteredKeys = snapshot.data ?? const <String>{};
                    return GridView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: visibleSubCategories.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.0,
                          ),
                      itemBuilder: (context, index) {
                        final subCat = visibleSubCategories[index];
                        final icon = _iconForSubCategory(subCat);
                        final vocab = subCat.vocabList;
                        final totalCount = vocab?.length ?? 0;
                        final masteredCount = vocab == null
                            ? 0
                            : vocab
                                  .where(
                                    (w) => masteredKeys.contains(w.paliRoman),
                                  )
                                  .length;

                        return Card(
                          margin: EdgeInsets.zero,
                          elevation: 1.5,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => DetailContentScreen(
                                    subCategory: subCat,
                                    currentLang: _currentLang,
                                    onLanguageToggle: _toggleLanguage,
                                    savedWords: widget.savedWords,
                                    onSavedWordToggle: widget.onSavedWordToggle,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: colors.secondaryContainer
                                          .withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      icon,
                                      size: 25,
                                      color: colors.onSecondaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isMm ? subCat.titleMm : subCat.titleEn,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      height: 1.25,
                                    ),
                                  ),
                                  if (totalCount > 0) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: masteredCount / totalCount,
                                        minHeight: 5,
                                        backgroundColor:
                                            colors.surfaceContainerHighest,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      isMm
                                          ? '$masteredCount/$totalCount ကျွမ်းကျင်'
                                          : '$masteredCount/$totalCount mastered',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildConversationPatternLevels(
    BuildContext context,
    ColorScheme colors,
    bool isMm,
  ) {
    final all = widget.category.subCategories;
    final beginner = all.where((s) => (s.level ?? 'beginner') == 'beginner').toList();
    final intermediate = all.where((s) => s.level == 'intermediate').toList();
    final advanced = all.where((s) => s.level == 'advanced').toList();

    final isWriting = widget.category.id == 'pali_sentence_writing';
    final isGatha = widget.category.id == 'pali_gatha_composition';
    final levels = [
      (
        id: 'beginner',
        titleMm: 'အခြေခံ',
        titleEn: 'Beginner',
        subtitleMm: isGatha
            ? 'အခြေခံ ဆန်းနှင့် ဂါထာစီကုံးနည်း (${beginner.length} ခန်း)'
            : isWriting
            ? 'အခြေခံ ပါဠိဝါကျရေးနည်း (${beginner.length} ခန်း)'
            : 'အခြေခံ ပါဠိစကားပြောပုံစံများ (${beginner.length} ခန်း)',
        subtitleEn: isGatha
            ? 'Foundations of Lahu/Garu, Gaṇas & Pathyāvatta (${beginner.length} lessons)'
            : isWriting
            ? 'Basic Pāḷi sentence writing (${beginner.length} lessons)'
            : 'Essential Pāḷi conversation patterns (${beginner.length} lessons)',
        icon: Icons.looks_one_rounded,
        count: beginner.length,
      ),
      (
        id: 'intermediate',
        titleMm: 'အလယ်အလတ်',
        titleEn: 'Intermediate',
        subtitleMm: intermediate.isEmpty
            ? 'မကြာမီ ထည့်သွင်းပါမည်'
            : (isGatha
                  ? 'အလယ်အလတ် သမဝုတ္တိဆန်း ဂါထာများ (${intermediate.length} ခန်း)'
                  : isWriting
                  ? 'အလယ်အလတ် ပါဠိဝါကျရေးနည်း (${intermediate.length} ခန်း)'
                  : 'အလယ်အလတ် စကားပြောပုံစံများ (${intermediate.length} ခန်း)'),
        subtitleEn: intermediate.isEmpty
            ? 'Coming soon'
            : (isGatha
                  ? 'Classical syllable meters: 11 to 19 syllables (${intermediate.length} lessons)'
                  : isWriting
                  ? 'Intermediate sentence writing (${intermediate.length} lessons)'
                  : 'Intermediate patterns (${intermediate.length} lessons)'),
        icon: Icons.looks_two_rounded,
        count: intermediate.length,
      ),
      (
        id: 'advanced',
        titleMm: 'အဆင့်မြင့်',
        titleEn: 'Advanced',
        subtitleMm: advanced.isEmpty
            ? 'မကြာမီ ထည့်သွင်းပါမည်'
            : (isGatha
                  ? 'မတြာဆန်းများ — အရိယာ၊ ဂီတိ၊ ဝေတာလီ (${advanced.length} ခန်း)'
                  : isWriting
                  ? 'အဆင့်မြင့် ပါဠိဝါကျရေးနည်း (${advanced.length} ခန်း)'
                  : 'အဆင့်မြင့် စကားပြောပုံစံများ (${advanced.length} ခန်း)'),
        subtitleEn: advanced.isEmpty
            ? 'Coming soon'
            : (isGatha
                  ? 'Mattāvutti metres: Ariyā, Gīti & Vetālīya (${advanced.length} lessons)'
                  : isWriting
                  ? 'Advanced sentence writing (${advanced.length} lessons)'
                  : 'Advanced patterns (${advanced.length} lessons)'),
        icon: Icons.looks_3_rounded,
        count: advanced.length,
      ),
    ];

    final totalCount = levels.length + (isGatha ? 1 : 0);

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: totalCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (isGatha && index == 0) {
          return Card(
            key: const Key('gatha_practice_hub_card'),
            elevation: 2,
            color: colors.primaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: colors.primary.withValues(alpha: 0.35),
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              leading: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.sports_esports_rounded,
                  size: 28,
                  color: colors.primary,
                ),
              ),
              title: Text(
                isMm
                    ? 'ဂါထာစီ ဂိမ်းနှင့် လေ့ကျင့်ခန်း'
                    : 'Gāthā Practice & Games',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  isMm
                      ? 'ဂိမ်း ၄ မျိုး + ကိုယ်ပိုင် ဂါထာစီ စတူဒီယို (Live ဆန်းစစ်စက်)'
                      : '4 Interactive Games + Live Gāthā Composer Studio',
                  style: TextStyle(color: colors.onPrimaryContainer),
                ),
              ),
              trailing: Icon(
                Icons.arrow_forward_ios_rounded,
                size: 18,
                color: colors.primary,
              ),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GathaPracticeHubScreen(
                      currentLang: _currentLang,
                      onLanguageToggle: _toggleLanguage,
                    ),
                  ),
                );
              },
            ),
          );
        }
        final lvl = levels[isGatha ? index - 1 : index];
        return Card(
          elevation: 1.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: colors.secondaryContainer.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                lvl.icon,
                size: 28,
                color: colors.onSecondaryContainer,
              ),
            ),
            title: Text(
              isMm ? lvl.titleMm : lvl.titleEn,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(isMm ? lvl.subtitleMm : lvl.subtitleEn),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => SubCategoryScreen(
                    category: widget.category,
                    currentLang: _currentLang,
                    onLanguageToggle: _toggleLanguage,
                    savedWords: widget.savedWords,
                    onSavedWordToggle: widget.onSavedWordToggle,
                    levelFilter: lvl.id,
                    titleOverride: isMm ? lvl.titleMm : lvl.titleEn,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
