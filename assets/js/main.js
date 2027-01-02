/* Pali Mala Family — Interactive UI Script
   Handles Language Toggle (MM/EN), Theme Toggle (Light/Dark),
   Mobile Navigation, Copy-to-Clipboard, and Dynamic Support Rendering. */

(function () {
  const html = document.documentElement;
  const config = window.PALI_MALA_CONFIG || {};

  // 1. Language state (default: Burmese 'mm')
  function applyLang(lang) {
    const valid = lang === "en" ? "en" : "mm";
    html.setAttribute("data-lang", valid);
    html.setAttribute("lang", valid === "en" ? "en" : "my");
    try { localStorage.setItem("pmf_lang", valid); } catch (_) {}
    document.querySelectorAll("[data-lang-toggle]").forEach((btn) => {
      btn.textContent = valid === "mm" ? "EN" : "မြန်မာ";
      btn.setAttribute("aria-label", valid === "mm" ? "Switch to English" : "မြန်မာဘာသာသို့ ပြောင်းရန်");
    });
  }

  // 2. Theme state (respects saved preference, falls back to system)
  function applyTheme(theme) {
    const valid = theme === "dark" ? "dark" : "light";
    html.setAttribute("data-theme", valid);
    try { localStorage.setItem("pmf_theme", valid); } catch (_) {}
    document.querySelectorAll("[data-theme-toggle]").forEach((btn) => {
      btn.textContent = valid === "dark" ? "☀️" : "🌙";
      btn.setAttribute("aria-label", valid === "dark" ? "Switch to Light Mode" : "Switch to Dark Mode");
    });
  }

  // Initialize preferences
  let savedLang = "mm";
  let savedTheme = null;
  try {
    savedLang = localStorage.getItem("pmf_lang") || "mm";
    savedTheme = localStorage.getItem("pmf_theme");
  } catch (_) {}

  if (!savedTheme) {
    savedTheme = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
  }

  applyLang(savedLang);
  applyTheme(savedTheme);

  // Toast helper
  function showToast(msg) {
    let toast = document.getElementById("pmf-toast");
    if (!toast) {
      toast = document.createElement("div");
      toast.id = "pmf-toast";
      toast.className = "toast";
      document.body.appendChild(toast);
    }
    toast.textContent = msg;
    toast.classList.add("show");
    clearTimeout(toast._timer);
    toast._timer = setTimeout(() => toast.classList.remove("show"), 2400);
  }

  function copyText(text) {
    if (!text) return;
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(() => {
        const isMm = html.getAttribute("data-lang") === "mm";
        showToast(isMm ? "ကူးယူပြီးပါပြီ — " + text : "Copied — " + text);
      });
    } else {
      const ta = document.createElement("textarea");
      ta.value = text;
      document.body.appendChild(ta);
      ta.select();
      document.execCommand("copy");
      document.body.removeChild(ta);
      const isMm = html.getAttribute("data-lang") === "mm";
      showToast(isMm ? "ကူးယူပြီးပါပြီ" : "Copied to clipboard");
    }
  }

  // Render Support Page dynamic cards from site-config.js
  function renderSupportMethods() {
    const localContainer = document.getElementById("local-payment-grid");
    const intlContainer = document.getElementById("intl-payment-grid");

    if (localContainer && config.support && Array.isArray(config.support.localMyanmar)) {
      localContainer.innerHTML = config.support.localMyanmar.map((item) => {
        const hasNumber = Boolean(item.accountNumber && item.accountNumber.trim());
        const hasQr = Boolean(item.qrImage && item.qrImage.trim());

        return `
          <div class="card payment-card">
            <div class="payment-header">
              <span class="payment-badge">${escapeHtml(item.name)}</span>
              <span class="pill">${escapeHtml(item.badge)}</span>
            </div>
            <p class="lang-mm">${escapeHtml(item.noteMm)}</p>
            <p class="lang-en">${escapeHtml(item.noteEn)}</p>
            <div class="payment-detail-box">
              <div class="payment-row">
                <span class="payment-label">
                  <span class="lang-mm">အကောင့်အမည်</span>
                  <span class="lang-en">Account Name</span>
                </span>
                <span class="payment-value">
                  ${item.accountName
                    ? escapeHtml(item.accountName)
                    : `<span class="lang-mm">${escapeHtml(item.accountNameMm || "မကြာမီ ထည့်သွင်းပါမည်")}</span><span class="lang-en">${escapeHtml(item.accountNameEn || "Coming Soon")}</span>`}
                </span>
              </div>
              <div class="payment-row">
                <span class="payment-label">
                  <span class="lang-mm">ဖုန်း / အကောင့်နံပါတ်</span>
                  <span class="lang-en">Number / Account</span>
                </span>
                <span class="payment-value">
                  ${hasNumber
                    ? escapeHtml(item.accountNumber)
                    : '<span class="lang-mm">မကြာမီ ထည့်သွင်းပါမည်</span><span class="lang-en">To be added soon</span>'}
                </span>
              </div>
            </div>
            ${hasQr
              ? `<div class="qr-box"><img src="${escapeHtml(item.qrImage)}" alt="${escapeHtml(item.name)} QR" /><div><span class="lang-mm">QR Scan ဖတ်၍ လွှဲနိုင်ပါသည်</span><span class="lang-en">Scan QR to support</span></div></div>`
              : `<div class="qr-box"><span class="lang-mm">QR Code ပုံကို မကြာမီ ထည့်သွင်းပေးပါမည်</span><span class="lang-en">QR Code will be added here soon</span></div>`
            }
            ${hasNumber
              ? `<div><button type="button" class="copy-btn" data-copy="${escapeHtml(item.accountNumber)}">📋 <span class="lang-mm">နံပါတ်ကူးယူရန်</span><span class="lang-en">Copy Number</span></button></div>`
              : ""
            }
          </div>
        `;
      }).join("");
    }

    if (intlContainer && config.support && Array.isArray(config.support.international)) {
      intlContainer.innerHTML = config.support.international.map((item) => {
        const hasUrl = Boolean(item.url && item.url.trim());
        const isMailto = hasUrl && item.url.startsWith("mailto:");
        return `
          <div class="card payment-card">
            <div class="payment-header">
              <span class="payment-badge">${escapeHtml(item.name)}</span>
              <span class="pill pill-gold">${escapeHtml(item.badge)}</span>
            </div>
            <p class="lang-mm">${escapeHtml(item.descriptionMm)}</p>
            <p class="lang-en">${escapeHtml(item.descriptionEn)}</p>
            <div style="margin-top: auto; padding-top: 8px;">
              ${hasUrl
                ? `<a class="btn btn-primary btn-sm" href="${escapeHtml(item.url)}" ${isMailto ? "" : 'target="_blank" rel="noopener noreferrer"'}>
                    <span class="lang-mm">${isMailto ? "အီးမေးလ်ဖြင့် ဆက်သွယ်ရန်" : item.name + " မှတစ်ဆင့် ထောက်ပံ့ရန် ↗"}</span>
                    <span class="lang-en">${isMailto ? "Contact via Email" : "Support via " + item.name + " ↗"}</span>
                   </a>`
                : `<span class="pill"><span class="lang-mm">လင့်ခ်ကို မကြာမီ ထည့်သွင်းပါမည်</span><span class="lang-en">Link coming soon</span></span>`
              }
            </div>
          </div>
        `;
      }).join("");
    }
  }

  // Hydrate App Store links from config
  function hydrateStoreLinks() {
    const paliBank = config.apps && config.apps.paliBank;
    if (!paliBank) return;

    document.querySelectorAll("[data-playstore-link]").forEach((el) => {
      if (paliBank.playStoreUrl) {
        el.setAttribute("href", paliBank.playStoreUrl);
      }
    });

    document.querySelectorAll("[data-appstore-link]").forEach((el) => {
      if (paliBank.appStoreUrl && paliBank.appStoreUrl.trim()) {
        el.setAttribute("href", paliBank.appStoreUrl);
        el.classList.remove("disabled");
      } else {
        el.classList.add("disabled");
      }
    });

    const social = config.social || {};
    document.querySelectorAll("[data-social-fb]").forEach((el) => {
      if (social.facebookUrl) {
        el.setAttribute("href", social.facebookUrl);
        el.style.display = "";
      }
    });
    document.querySelectorAll("[data-social-tg]").forEach((el) => {
      if (social.telegramUrl) {
        el.setAttribute("href", social.telegramUrl);
        el.style.display = "";
      }
    });
  }

  function escapeHtml(str) {
    return String(str || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  document.addEventListener("DOMContentLoaded", function () {
    // Bind language toggles
    document.querySelectorAll("[data-lang-toggle]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const current = html.getAttribute("data-lang");
        applyLang(current === "mm" ? "en" : "mm");
      });
    });

    // Bind theme toggles
    document.querySelectorAll("[data-theme-toggle]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const current = html.getAttribute("data-theme");
        applyTheme(current === "dark" ? "light" : "dark");
      });
    });

    // Mobile menu toggle
    const menuBtn = document.querySelector("[data-mobile-menu]");
    const navLinks = document.querySelector(".nav-links");
    if (menuBtn && navLinks) {
      menuBtn.addEventListener("click", () => {
        navLinks.classList.toggle("open");
      });
    }

    renderSupportMethods();
    hydrateStoreLinks();

    // Copy buttons (delegated)
    document.addEventListener("click", (e) => {
      const btn = e.target.closest("[data-copy]");
      if (btn) {
        copyText(btn.getAttribute("data-copy"));
      }
    });
  });
})();
