import 'package:flutter/material.dart';

import '../services/tts_service.dart';

/// Step-by-step guide explaining how to install/enable Kannada (kn-IN) TTS
/// voice used for phonetic Pāḷi pronunciation on Android and iOS devices.
class TtsSetupGuideDialog extends StatelessWidget {
  final bool isMyanmar;
  final String? samplePaliRoman;

  const TtsSetupGuideDialog({
    super.key,
    required this.isMyanmar,
    this.samplePaliRoman,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isMyanmar,
    String? samplePaliRoman,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => TtsSetupGuideDialog(
        isMyanmar: isMyanmar,
        samplePaliRoman: samplePaliRoman,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.record_voice_over_rounded, color: colors.primary),
      title: Text(
        isMyanmar
            ? 'ပါဠိအသံထွက် တပ်ဆင်နည်း'
            : 'How to Enable Pāḷi Pronunciation',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isMyanmar
                  ? 'ပါဠိအသံထွက် မှန်ကန်စွာ နားထောင်နိုင်ရန် ဖုန်းတွင် Kannada (kn-IN) အသံဒေတာ ထည့်သွင်းထားရန် လိုအပ်ပါသည်။'
                  : 'Pali Bank uses the phonetic Kannada (kn-IN) voice for accurate Pāḷi pronunciation. Please install it in your device settings:',
              style: const TextStyle(height: 1.4),
            ),
            const SizedBox(height: 12),
            Text(
              'Android',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isMyanmar
                  ? '၁။ Settings → System (သို့) Accessibility → Text-to-speech output ကို ဖွင့်ပါ။\n'
                        '၂။ Preferred engine တွင် Speech Recognition & Synthesis from Google ကို ရွေးပြီး ဘေးက ဂီယာပုံ (⚙️) ကို နှိပ်ပါ။\n'
                        '၃။ Install voice data → Kannada (India) ကို ဒေါင်းလုဒ်လုပ်ပါ။'
                  : '1. Open Settings → System / Accessibility → Text-to-speech output.\n'
                        '2. Select Google Speech Services and tap the gear icon (⚙️).\n'
                        '3. Tap Install voice data → download Kannada (India).',
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 12),
            Text(
              'iOS (iPhone / iPad)',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isMyanmar
                  ? '၁။ Settings → Accessibility → Spoken Content → Voices ကို ဖွင့်ပါ။\n'
                        '၂။ Kannada ကို ရွေးပြီး အသံတစ်ခု ဒေါင်းလုဒ်လုပ်ပါ။'
                  : '1. Open Settings → Accessibility → Spoken Content → Voices.\n'
                        '2. Choose Kannada and download a voice.',
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isMyanmar ? 'ပိတ်မည်' : 'Close'),
        ),
        FilledButton.icon(
          onPressed: () async {
            Navigator.pop(context);
            await TtsService.speakPali(
              samplePaliRoman ?? 'Buddhaṃ saraṇaṃ gacchāmi.',
            );
          },
          icon: const Icon(Icons.volume_up_rounded),
          label: Text(isMyanmar ? 'အသံပြန်စမ်းရန်' : 'Test Audio'),
        ),
      ],
    );
  }
}
