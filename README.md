# Pali Mala Family — Official Website

Static multi-page website for **Pali Mala Family** (`palimalafamily`), designed for **Cloudflare Pages** with zero hosting cost ($0/month).

## Structure
- `/` (`index.html`) — Pali Mala Family Hub (All Pāḷi Apps + Mission)
- `/palibank/` (`palibank/index.html`) — Pali Bank App Showcase & Store Downloads
- `/palibank/privacy.html` — Privacy Policy (Play Store & App Store)
- `/palibank/terms.html` — Terms of Service
- `/palibank/delete-account.html` — Account & Data Deletion
- `/palibank/child-safety.html` — Child Safety Standards
- `/support/` (`support/index.html`) — Voluntary Support / Donate Page (Local Myanmar + International + Free Support)

## ငွေလွှဲအချက်အလက်နှင့် လင့်ခ်များ ပြင်ဆင်နည်း (How to Update Payment & Links)
1. `assets/js/site-config.js` ဖိုင်တစ်ခုတည်းကို ဖွင့်ပြီး အောက်ပါတို့ကို ဖြည့်စွက်ပါ –
   - `apps.paliBank.appStoreUrl` — Apple App Store လင့်ခ်
   - `support.localMyanmar` — KBZPay, WavePay, AYA/CB Pay, Bank အကောင့်အမည်၊ နံပါတ်နှင့် QR ပုံလမ်းကြောင်း (`/assets/img/qr-kpay.png` စသည်)
   - `support.international` — Ko-fi, Buy Me a Coffee လင့်ခ်များ
2. QR Code ပုံများထည့်လိုပါက `assets/img/` ဖိုဒါထဲသို့ ထည့်ပြီး `site-config.js` တွင် လမ်းကြောင်းညွှန်းပေးပါ။
3. GitHub သို့ Push လုပ်လိုက်ရုံဖြင့် Cloudflare Pages တွင် အလိုအလျောက် Update ဖြစ်သွားပါမည်။
