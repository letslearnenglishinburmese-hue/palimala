# Pali Mala Family — Official Website & Pali Mala Journal

Static multi-page website for **Pali Mala Family** (`palimalafamily`), designed for **Cloudflare Pages** with zero hosting cost ($0/month).

## Structure
- `/` (`index.html`) — Pali Mala Family Hub (All Pāḷi Apps + Pali Mala Journal Spotlight)
- `/palibank/` (`palibank/index.html`) — Pali Bank App Showcase & Store Downloads
- `/journal/` (`journal/index.html`) — **ပါဠိမာလာ ဂျာနယ် (Pali Mala Journal)** — Monthly bilingual digital Pāḷi journal
- `/support/` (`support/index.html`) — Voluntary Support / Donate Page (Local Myanmar + International + Free Support)
- `/palibank/privacy.html`, `terms.html`, `delete-account.html`, `child-safety.html` — Bilingual Policies

## ပါဠိမာလာ ဂျာနယ် ဆောင်းပါးအသစ် ထည့်သွင်းနည်း (Adding a New Journal Article)
1. `website/journal/content/articles/` ဖိုဒါထဲတွင် `.md` ဖိုင်အသစ်တစ်ခု ဖန်တီးပါ (ဥပမာ `04-my-pali-essay.md`)။
2. ထိပ်ပိုင်းတွင် Frontmatter (`titleMm`, `titleEn`, `slug`, `issue`, `issueTitleMm`, `issueTitleEn`, `category`, `authorMm`, `authorEn`, `date`, `excerptMm`, `excerptEn`) ထည့်ပြီး မြန်မာစာမူရေးပါ။ အင်္ဂလိပ်ဘာသာပြန်ပါ ထည့်လိုပါက `<!-- EN -->` ခံပြီး အောက်တွင် ဆက်ရေးပါ။
   - **Categories (`category`):** `editorial`, `essays`, `stories`, `grammar`, `teaching`, `gatha`, `usage`, `interviews`
3. Terminal တွင် အောက်ပါ command ကို run ပါ —
   ```bash
   node website/build-journal.mjs
   ```
4. Cloudflare Pages ပေါ်သို့ တင်ရန် —
   ```bash
   npx wrangler pages deploy website --project-name=palimalafamily --branch=website
   ```

## ငွေလွှဲအချက်အလက်နှင့် လင့်ခ်များ ပြင်ဆင်နည်း
`website/assets/js/site-config.js` ဖိုင်တစ်ခုတည်းတွင် KBZPay, WavePay, Bank, Ko-fi, Buy Me a Coffee နှင့် App Store လင့်ခ်များကို ပြင်ဆင်ပြီး ပြန်တင်နိုင်ပါသည်။
