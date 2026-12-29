import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const String kPaliPrivacyPolicyUrl =
    'https://letslearnenglishinburmese-hue.github.io/palimala/privacy-policy.html';
const String kPaliTermsOfServiceUrl =
    'https://letslearnenglishinburmese-hue.github.io/palimala/terms-of-service.html';
const String kPaliDeleteAccountUrl =
    'https://letslearnenglishinburmese-hue.github.io/palimala/delete-account.html';

/// Displays Pali Bank's clear Privacy Policy & Community Safety overview
/// (Play Store UGC, AI Content & Account Deletion compliant).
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
                    ? 'Pali Bank သည် ပါဠိစကားပြောခန်းနှင့် ပါဠိပို့စ်များ အသုံးပြုရန်အတွက်သာ သင်ကိုယ်တိုင် ဖြည့်သွင်းသော အီးမေးလ်၊ အမည်၊ ပါဠိအဆင့်၊ ပရိုဖိုင်အချက်အလက်နှင့် သင်ရွေးချယ်တင်သော ဓာတ်ပုံများကို သိမ်းဆည်းပါသည်။ Feedback ပေးပို့ရာတွင်လည်း ထည့်သွင်းထားသော စာသား/ပုံများကိုသာ လက်ခံပါသည်။ ကြော်ငြာခြေရာခံစနစ် (Ad Tracking) လုံးဝ မပါဝင်ပါ။'
                    : 'Pali Bank stores only the email, display name, Pāḷi rank, profile details, and optional photos you provide for Pāḷi Chat and Pāḷi Posts, plus any feedback you choose to submit. We do not sell data or use ad trackers.',
              ),
              _policySection(
                theme,
                isMm
                    ? '၂။ ဓာတ်ပုံသိမ်းဆည်းမှု၊ AI စစ်ဆေးခန်းနှင့် ပြင်ပဝန်ဆောင်မှုများ'
                    : '2. Photos, AI Checker & Third-Party Services',
                isMm
                    ? 'သင်တင်သော ပရိုဖိုင်/စကားပြောခန်း/ပို့စ်/Feedback ဓာတ်ပုံများကို HTTPS ဖြင့် Cloudinary တွင် သိမ်းဆည်းပြသပါသည်။ Push notification များနှင့် AI ပါဠိသဒ္ဒါ စစ်ဆေးခြင်းအတွက် Cloudflare Worker ကို အသုံးပြုပြီး သင်ကိုယ်တိုင် AI ဖြင့် စစ်ဆေးရန် ပေးပို့သော ပါဠိဝါကျကိုသာ Google Gemini API သို့ ပို့ပါသည်။ အက်ပ်မွမ်းမံမှုများအတွက် Shorebird Code Push ကို အသုံးပြုပါသည်။'
                    : 'Optional photos you upload (profile, chat, posts, feedback) are sent over HTTPS to Cloudinary for hosting. Cloudflare Workers relay push notifications and proxy sentences you explicitly submit to the Google Gemini API. App updates may use Shorebird Code Push.',
              ),
              _policySection(
                theme,
                isMm
                    ? '၃။ ဒေတာသိမ်းဆည်းမှု မူဝါဒ (Retention Policy)'
                    : '3. Data Retention Policy',
                isMm
                    ? 'စကားပြောခန်း စာများကို ၁၅ ရက်၊ ပုံမှန် ပါဠိပို့စ်များကို ၆၀ ရက် သိမ်းဆည်းမှု မူဝါဒ (retention policy) သတ်မှတ်ထားပါသည်။'
                    : 'Chat messages follow a 15-day retention policy and standard Pāḷi posts follow a 60-day retention policy.',
              ),
              _policySection(
                theme,
                isMm
                    ? '၄။ အကောင့်အပြီးဖျက်ပိုင်ခွင့် (Account Deletion)'
                    : '4. Permanent Account Deletion',
                isMm
                    ? 'စကားပြောခန်း ဆက်တင် → “အကောင့် အပြီးဖျက်ရန်” (သို့မဟုတ် Chat Profile → အကောင့်ဖျက်မည်) မှတစ်ဆင့် သင့်အကောင့်၊ စာများ၊ DM နှင့် ပို့စ်များအားလုံးကို အချိန်မရွေး အပြီးဖျက်သိမ်းနိုင်ပါသည်။'
                    : 'You can permanently delete your account and all associated chat messages, DMs, and posts anytime from Chat Settings → Delete Account Permanently (or Chat Profile → Delete Account).',
              ),
              _policySection(
                theme,
                isMm ? '၅။ ဘေးကင်းလုံခြုံရေးနှင့် ထိန်းသိမ်းမှု' : '5. Safety & Moderation',
                isMm
                    ? 'မသင့်လျော်သော စာ/ပို့စ်/AI ရလဒ်များကို တိုင်ကြား (Report) ခြင်းနှင့် အသုံးပြုသူကို ပိတ်ဆို့ (Block) ခြင်းများ ပြုလုပ်နိုင်ပြီး Admin များက စနစ်တကျ စစ်ဆေးအရေးယူပါသည်။\n\nဆက်သွယ်ရန်: palimalafamily@gmail.com'
                    : 'Users can report inappropriate messages, posts, or AI outputs and block abusive users at any time. Admins review reports promptly.\n\nContact: palimalafamily@gmail.com',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final uri = Uri.parse(kPaliTermsOfServiceUrl);
              try {
                final opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!opened) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isMm
                            ? 'ဝဘ်ဆိုဒ်ကို ဖွင့်၍ မရပါ။'
                            : 'Could not open the terms of service link.',
                      ),
                    ),
                  );
                }
              } catch (_) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      isMm
                          ? 'ဝဘ်ဆိုဒ်ကို ဖွင့်၍ မရပါ။'
                          : 'Could not open the terms of service link.',
                    ),
                  ),
                );
              }
            },
            child: Text(isMm ? 'စည်းမျဉ်းများ' : 'Terms'),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final uri = Uri.parse(kPaliPrivacyPolicyUrl);
              try {
                final opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!opened) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isMm
                            ? 'ဝဘ်ဆိုဒ်ကို ဖွင့်၍ မရပါ။'
                            : 'Could not open the privacy policy link.',
                      ),
                    ),
                  );
                }
              } catch (_) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      isMm
                          ? 'ဝဘ်ဆိုဒ်ကို ဖွင့်၍ မရပါ။'
                          : 'Could not open the privacy policy link.',
                    ),
                  ),
                );
              }
            },
            child: Text(isMm ? 'ဝဘ်ဆိုဒ်တွင် ဖတ်ရန်' : 'Open Web Policy'),
          ),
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
