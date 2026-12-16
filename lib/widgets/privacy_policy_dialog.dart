import 'package:flutter/material.dart';

/// Displays Pali Bank's clear Privacy Policy & Community Safety overview
/// (Play Store UGC & Account Deletion compliant).
Future<void> showPaliPrivacyPolicyDialog(
  BuildContext context, {
  required bool isMyanmar,
}) async {
  final isMm = isMyanmar;
  await showDialog<void>(
    context: context,
    builder: (dlgCtx) {
      final theme = Theme.of(dlgCtx);
      final colors = theme.colorScheme;
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.privacy_tip_outlined, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMm ? 'ကိုယ်ရေးလုံခြုံမှု မူဝါဒ' : 'Privacy Policy & Safety',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _policySection(
                theme,
                isMm ? '၁။ ကောက်ယူသော အချက်အလက်များ' : '1. Data We Collect',
                isMm
                    ? 'Pali Bank သည် ပါဠိစကားပြောခန်းနှင့် ပါဠိပို့စ်များ အသုံးပြုရန်အတွက်သာ သင်ကိုယ်တိုင် ဖြည့်သွင်းသော အီးမေးလ်၊ အမည်၊ ပါဠိအဆင့်နှင့် ပရိုဖိုင်အချက်အလက်များကို Firebase တွင် လုံခြုံစွာ သိမ်းဆည်းပါသည်။ ကြော်ငြာခြေရာခံစနစ် (Ad Tracking) လုံးဝ မပါဝင်ပါ။'
                    : 'Pali Bank stores only the email, display name, Pāḷi rank, and profile details you provide to use Pāḷi Chat and Pāḷi Posts on Firebase. We do not sell data or use ad trackers.',
              ),
              _policySection(
                theme,
                isMm
                    ? '၂။ အလိုအလျောက် ဖျက်သိမ်းမှု (Auto-Delete)'
                    : '2. Automatic Data Expiry',
                isMm
                    ? 'စကားပြောခန်း စာများကို ၁၅ ရက်ပြည့်လျှင်လည်းကောင်း၊ ပုံမှန် ပါဠိပို့စ်များကို ၆၀ ရက်ပြည့်လျှင်လည်းကောင်း အလိုအလျောက် ဖျက်သိမ်းပေးပါသည်။'
                    : 'Chat messages automatically expire after 15 days and standard Pāḷi posts automatically expire after 60 days.',
              ),
              _policySection(
                theme,
                isMm
                    ? '၃။ အကောင့်အပြီးဖျက်ပိုင်ခွင့် (Account Deletion)'
                    : '3. Permanent Account Deletion',
                isMm
                    ? 'စကားပြောခန်း ပရိုဖိုင် → ကိုယ်ရေးလုံခြုံမှု → “အကောင့်ကို အပြီးဖျက်မည်” မှတစ်ဆင့် သင့်အကောင့်၊ စာများ၊ DM နှင့် ပို့စ်များအားလုံးကို အချိန်မရွေး အပြီးဖျက်သိမ်းနိုင်ပါသည်။'
                    : 'You can permanently delete your account and all associated chat messages, DMs, and posts anytime from Chat Profile → Privacy → Delete Account.',
              ),
              _policySection(
                theme,
                isMm ? '၄။ ဘေးကင်းလုံခြုံရေးနှင့် ထိန်းသိမ်းမှု' : '4. Safety & Moderation',
                isMm
                    ? 'မသင့်လျော်သော စာ/ပို့စ်များကို တိုင်ကြား (Report) ခြင်းနှင့် အသုံးပြုသူကို ပိတ်ဆို့ (Block) ခြင်းများ ပြုလုပ်နိုင်ပြီး Admin များက စနစ်တကျ စစ်ဆေးအရေးယူပါသည်။\n\nဆက်သွယ်ရန်: palimalafamily@gmail.com'
                    : 'Users can report inappropriate content and block abusive users at any time. Admins review reports promptly.\n\nContact: palimalafamily@gmail.com',
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: Text(isMm ? 'နားလည်ပါပြီ' : 'Got it'),
          ),
        ],
      );
    },
  );
}

Widget _policySection(ThemeData theme, String title, String body) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          body,
          style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
        ),
      ],
    ),
  );
}
