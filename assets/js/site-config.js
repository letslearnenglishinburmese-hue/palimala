/**
 * Pali Mala Family — Central Site Configuration
 * ------------------------------------------------------------
 * ငွေလွှဲအချက်အလက်များ၊ QR ပုံများ၊ App Store လင့်ခ်များနှင့်
 * Facebook / Telegram လင့်ခ်များကို ဤဖိုင်တစ်ခုတည်းတွင် ပြင်ဆင်ရုံဖြင့်
 * Website တစ်ခုလုံးတွင် အလိုအလျောက် ပြောင်းလဲသွားမည်ဖြစ်ပါသည်။
 */
window.PALI_MALA_CONFIG = {
  brandName: "Pali Mala Family",
  email: "palimalafamily@gmail.com",
  developerNameEn: "Ven. Indakālaṅkāra (Shan State Buddhist University)",
  developerNameMm: "အရှင်ဣန္ဒကာလင်္ကာရ (ရှမ်းပြည်နယ်ဗုဒ္ဓတက္ကသိုလ်)",
  foundationName: "Dhammapariyāya Foundation",
  foundationUrl: "https://dhammapariyaya.org/",

  // Community Links (အသင့်ဖြစ်သောအခါ လင့်ခ်အစစ်ထည့်ပါ)
  social: {
    facebookUrl: "", // ဥပမာ: "https://facebook.com/palimalafamily"
    telegramUrl: "", // ဥပမာ: "https://t.me/palimalafamily"
    youtubeUrl: ""   // ဥပမာ: "https://youtube.com/@palimalafamily"
  },

  // App Store Links
  apps: {
    paliBank: {
      playStoreUrl: "https://play.google.com/store/apps/details?id=com.palimala.app",
      appStoreUrl: "", // App Store တင်ပြီးပါက URL ထည့်ပါ (မထည့်သေးပါက Coming Soon ပြမည်)
      version: "1.0.13"
    }
  },

  // Support / Donation Methods (အသေးစိတ်အချက်အလက်များကို နောက်မှ ဤနေရာတွင် ဖြည့်စွက်ပါ)
  support: {
    localMyanmar: [
      {
        id: "kpay",
        name: "KBZPay (KPay)",
        badge: "Myanmar Local",
        accountNameMm: "မကြာမီ ထည့်သွင်းပါမည်",
        accountNameEn: "Coming Soon",
        accountNumber: "", // ဥပမာ: "09-XXXXXXXXX"
        noteMm: "KBZPay မှတစ်ဆင့် လွယ်ကူစွာ ထောက်ပံ့လှူဒါန်းနိုင်ပါသည်။",
        noteEn: "Quick local transfer via KBZPay.",
        qrImage: "" // ဥပမာ: "/assets/img/qr-kpay.png"
      },
      {
        id: "wavepay",
        name: "WavePay",
        badge: "Myanmar Local",
        accountNameMm: "မကြာမီ ထည့်သွင်းပါမည်",
        accountNameEn: "Coming Soon",
        accountNumber: "", // ဥပမာ: "09-XXXXXXXXX"
        noteMm: "WavePay အကောင့်မှတစ်ဆင့် ထောက်ပံ့လှူဒါန်းနိုင်ပါသည်။",
        noteEn: "Quick local transfer via WavePay.",
        qrImage: "" // ဥပမာ: "/assets/img/qr-wave.png"
      },
      {
        id: "ayapay_cbpay",
        name: "AYA Pay / CB Pay",
        badge: "Myanmar Local",
        accountNameMm: "မကြာမီ ထည့်သွင်းပါမည်",
        accountNameEn: "Coming Soon",
        accountNumber: "",
        noteMm: "AYA Pay သို့မဟုတ် CB Pay မှတစ်ဆင့် ထောက်ပံ့နိုင်ပါသည်။",
        noteEn: "Local wallet transfer via AYA Pay or CB Pay.",
        qrImage: ""
      },
      {
        id: "myanmar_bank",
        name: "Local Bank Transfer (KBZ / CB / AYA)",
        badge: "Bank Account",
        accountNameMm: "မကြာမီ ထည့်သွင်းပါမည်",
        accountNameEn: "Coming Soon",
        accountNumber: "", // ဥပမာ: "KBZ Bank: XXXX-XXXX-XXXX-XXXX"
        noteMm: "ပြည်တွင်းဘဏ်အကောင့်မှတစ်ဆင့် တိုက်ရိုက်လွှဲပြောင်းနိုင်ပါသည်။",
        noteEn: "Direct Myanmar bank account transfer.",
        qrImage: ""
      }
    ],
    international: [
      {
        id: "kofi",
        name: "Ko-fi",
        badge: "Global • Card / PayPal",
        descriptionMm: "နိုင်ငံတကာ Visa / Mastercard / PayPal ဖြင့် တစ်ကြိမ်တည်း သို့မဟုတ် လစဉ် ထောက်ပံ့နိုင်ပါသည်။",
        descriptionEn: "Support one-time or monthly from anywhere via Card or PayPal (0% platform fee on tips).",
        url: "" // ဥပမာ: "https://ko-fi.com/palimalafamily"
      },
      {
        id: "buymeacoffee",
        name: "Buy Me a Coffee",
        badge: "Global • Apple Pay / Card",
        descriptionMm: "Apple Pay၊ Google Pay နှင့် နိုင်ငံတကာကတ်များဖြင့် အလွယ်တကူ ထောက်ပံ့နိုင်ပါသည်။",
        descriptionEn: "Fast international support via Apple Pay, Google Pay, or Credit/Debit Card.",
        url: "" // ဥပမာ: "https://buymeacoffee.com/palimalafamily"
      },
      {
        id: "paypal_wise",
        name: "PayPal / Wise / International Bank",
        badge: "Global Transfer",
        descriptionMm: "ပြည်ပမှ တိုက်ရိုက်ငွေလွှဲထောက်ပံ့လိုသူများအတွက် အီးမေးလ်ဖြင့် ဆက်သွယ်မေးမြန်းနိုင်ပါသည်။",
        descriptionEn: "For direct international transfer via PayPal, Wise, or SWIFT, please reach out by email.",
        url: "mailto:palimalafamily@gmail.com?subject=Support%20Pali%20Mala%20Family"
      }
    ]
  }
};
