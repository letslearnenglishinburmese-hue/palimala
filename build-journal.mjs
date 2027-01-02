#!/usr/bin/env node
/**
 * Pali Mala Journal — Zero-Dependency Markdown Static Generator
 * -------------------------------------------------------------
 * Reads Markdown (.md) articles from website/journal/content/articles/
 * and generates:
 *   1. website/journal/articles/<slug>.html (SEO + OpenGraph + Print-ready)
 *   2. website/journal/index.html           (Journal Hub with Search, Issue & Category filters)
 *   3. website/journal/index.json           (Machine-readable catalog for Pali Bank App)
 *
 * Usage:
 *   node website/build-journal.mjs
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const contentDir = path.join(__dirname, "journal", "content", "articles");
const outArticlesDir = path.join(__dirname, "journal", "articles");
const outJournalIndex = path.join(__dirname, "journal", "index.html");
const outJournalJson = path.join(__dirname, "journal", "index.json");

const CATEGORIES = [
  { id: "editorial", icon: "✍️", mm: "အယ်ဒီတာ့အာဘော်နှင့် စာအုပ်မိတ်ဆက်", en: "Editorial & Reviews" },
  { id: "essays", icon: "📜", mm: "ပါဠိစာတမ်းများ", en: "Pāḷi Essays & Research" },
  { id: "stories", icon: "🌿", mm: "ပါဠိပုံပြင်များ", en: "Pāḷi Stories" },
  { id: "grammar", icon: "📐", mm: "ပါဠိသဒ္ဒါ", en: "Pāḷi Grammar" },
  { id: "teaching", icon: "📖", mm: "ပါဠိသင်ကြားနည်းများ", en: "Teaching & Learning Methods" },
  { id: "gatha", icon: "🪷", mm: "ပါဠိဂါထာရေးဖွဲ့နည်း", en: "Gāthā & Poetry" },
  { id: "usage", icon: "🗣️", mm: "ပါဠိစကားပြောနှင့် အသုံးအနှုန်း", en: "Pāḷi Usage & Expression" },
  { id: "interviews", icon: "🎙️", mm: "ကလောင်ရှင်များနှင့် တွေ့ဆုံမေးမြန်းခန်း", en: "Authors & Interviews" }
];

const CATEGORY_MAP = Object.fromEntries(CATEGORIES.map((c) => [c.id, c]));

function escapeHtml(str) {
  return String(str || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function parseFrontmatter(raw) {
  const match = raw.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n([\s\S]*)$/);
  if (!match) {
    return { meta: {}, body: raw };
  }
  const meta = {};
  for (const line of match[1].split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const idx = trimmed.indexOf(":");
    if (idx === -1) continue;
    const key = trimmed.slice(0, idx).trim();
    let val = trimmed.slice(idx + 1).trim();
    if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
      val = val.slice(1, -1);
    }
    meta[key] = val;
  }
  return { meta, body: match[2].trim() };
}

function inlineMarkdown(text) {
  let out = escapeHtml(text);
  out = out.replace(/`([^`]+)`/g, "<code>$1</code>");
  out = out.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
  out = out.replace(/\*([^*]+)\*/g, "<em>$1</em>");
  out = out.replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+|\/[^\s)]+)\)/g, '<a href="$2" target="_blank" rel="noopener noreferrer">$1</a>');
  return out;
}

function markdownToHtml(md) {
  const lines = md.replace(/\r\n/g, "\n").split("\n");
  const blocks = [];
  let i = 0;

  while (i < lines.length) {
    const line = lines[i];
    if (!line.trim()) {
      i++;
      continue;
    }

    // Horizontal rule
    if (/^---+$/.test(line.trim())) {
      blocks.push("<hr />");
      i++;
      continue;
    }

    // Headings
    const hMatch = line.match(/^(#{1,3})\s+(.*)$/);
    if (hMatch) {
      const level = Math.min(3, Math.max(2, hMatch[1].length));
      blocks.push(`<h${level}>${inlineMarkdown(hMatch[2].trim())}</h${level}>`);
      i++;
      continue;
    }

    // Blockquote (great for Pali Gatha verses)
    if (line.trim().startsWith(">")) {
      const qLines = [];
      while (i < lines.length && lines[i].trim().startsWith(">")) {
        qLines.push(lines[i].trim().replace(/^>\s?/, ""));
        i++;
      }
      const qHtml = qLines.map((l) => inlineMarkdown(l)).join("<br />");
      blocks.push(`<blockquote><p>${qHtml}</p></blockquote>`);
      continue;
    }

    // Unordered list
    if (/^[-*]\s+/.test(line.trim())) {
      const items = [];
      while (i < lines.length && /^[-*]\s+/.test(lines[i].trim())) {
        items.push(`<li>${inlineMarkdown(lines[i].trim().replace(/^[-*]\s+/, ""))}</li>`);
        i++;
      }
      blocks.push(`<ul>${items.join("")}</ul>`);
      continue;
    }

    // Ordered list
    if (/^\d+\.\s+/.test(line.trim())) {
      const items = [];
      while (i < lines.length && /^\d+\.\s+/.test(lines[i].trim())) {
        items.push(`<li>${inlineMarkdown(lines[i].trim().replace(/^\d+\.\s+/, ""))}</li>`);
        i++;
      }
      blocks.push(`<ol>${items.join("")}</ol>`);
      continue;
    }

    // Paragraph
    const pLines = [];
    while (
      i < lines.length &&
      lines[i].trim() &&
      !/^#{1,3}\s+/.test(lines[i]) &&
      !lines[i].trim().startsWith(">") &&
      !/^[-*]\s+/.test(lines[i].trim()) &&
      !/^\d+\.\s+/.test(lines[i].trim()) &&
      !/^---+$/.test(lines[i].trim())
    ) {
      pLines.push(lines[i].trim());
      i++;
    }
    blocks.push(`<p>${pLines.map((l) => inlineMarkdown(l)).join("<br />")}</p>`);
  }

  return blocks.join("\n");
}

function estimateMinutes(text) {
  const words = text.trim().split(/\s+/).filter(Boolean).length;
  return Math.max(1, Math.round(words / 170));
}

function renderHeader(activePath) {
  return `  <header class="site-header">
    <div class="container nav-inner">
      <a class="brand" href="/">
        <img class="brand-mark" src="/assets/img/pali-bank-logo.png" alt="Pali Mala Family Logo" />
        <span>
          Pali Mala Family
          <span class="brand-sub">Pali Mala Journal</span>
        </span>
      </a>

      <nav class="nav-links" aria-label="Main Navigation">
        <a href="/"><span class="lang-mm">ပင်မစာမျက်နှာ</span><span class="lang-en">Home</span></a>
        <a href="/palibank/"><span class="lang-mm">Pali Bank App</span><span class="lang-en">Pali Bank</span></a>
        <a href="/journal/"${activePath === "journal" ? ' class="active"' : ""}><span class="lang-mm">ပါဠိဂျာနယ်</span><span class="lang-en">Journal</span></a>
        <a href="/support/"><span class="lang-mm">ထောက်ပံ့ကူညီရန်</span><span class="lang-en">Support</span></a>
        <a href="/palibank/privacy.html"><span class="lang-mm">မူဝါဒ</span><span class="lang-en">Privacy</span></a>
      </nav>

      <div class="nav-actions">
        <button type="button" class="icon-btn" data-lang-toggle>EN</button>
        <button type="button" class="icon-btn" data-theme-toggle>🌙</button>
        <button type="button" class="icon-btn mobile-toggle" data-mobile-menu aria-label="Toggle Menu">☰</button>
      </div>
    </div>
  </header>`;
}

function renderFooter() {
  return `  <footer class="site-footer">
    <div class="container">
      <div class="footer-grid">
        <div>
          <p class="footer-title">
            <span class="lang-mm">ပါဠိမာလာ ဂျာနယ် (Pali Mala Journal)</span>
            <span class="lang-en">Pali Mala Journal</span>
          </p>
          <p class="meta lang-mm">
            Pali Mala Family မှ လစဉ်ထုတ်ဝေသော ပါဠိစာပေ၊ သဒ္ဒါ၊ ဂါထာနှင့် ပညာရေး အွန်လိုင်းဂျာနယ်။
          </p>
          <p class="meta lang-en">
            Monthly digital Pāḷi literature, grammar, gāthā, and study journal published by Pali Mala Family.
          </p>
        </div>
        <div>
          <p class="footer-title">
            <span class="lang-mm">စာမျက်နှာများ</span>
            <span class="lang-en">Pages</span>
          </p>
          <ul class="footer-links">
            <li><a href="/">Home</a></li>
            <li><a href="/palibank/">Pali Bank App</a></li>
            <li><a href="/journal/">Pali Mala Journal</a></li>
            <li><a href="/support/">Support / Donate</a></li>
          </ul>
        </div>
        <div>
          <p class="footer-title">
            <span class="lang-mm">မူဝါဒနှင့် ဆက်သွယ်ရန်</span>
            <span class="lang-en">Policies &amp; Contact</span>
          </p>
          <ul class="footer-links">
            <li><a href="/palibank/privacy.html">Privacy Policy</a></li>
            <li><a href="/palibank/terms.html">Terms of Service</a></li>
            <li><a href="mailto:palimalafamily@gmail.com">palimalafamily@gmail.com</a></li>
          </ul>
        </div>
      </div>
      <div class="footer-bottom">
        <span>&copy; 2027 Pali Mala Family &bull; Pali Mala Journal</span>
        <span>Built with Mettā for Pāḷi Learners Worldwide 🪷</span>
      </div>
    </div>
  </footer>`;
}

function renderArticlePage(article) {
  const cat = CATEGORY_MAP[article.category] || CATEGORIES[0];
  const hasBilingualBody = article.bodyEn && article.bodyEn.trim().length > 0;
  const mmHtml = markdownToHtml(article.bodyMm);
  const enHtml = hasBilingualBody ? markdownToHtml(article.bodyEn) : mmHtml;

  return `<!DOCTYPE html>
<html lang="my" data-lang="mm">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${escapeHtml(article.titleEn || article.titleMm)} — Pali Mala Journal</title>
  <meta name="description" content="${escapeHtml(article.excerptEn || article.excerptMm)}" />
  <meta property="og:title" content="${escapeHtml(article.titleMm)} | Pali Mala Journal" />
  <meta property="og:description" content="${escapeHtml(article.excerptMm || article.excerptEn)}" />
  <meta property="og:type" content="article" />
  <meta property="og:image" content="https://palimalafamily.pages.dev/assets/img/pali-bank-logo.png" />
  <link rel="icon" type="image/png" href="/assets/img/pali-bank-logo.png" />
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700;800&display=swap" rel="stylesheet" />
  <link rel="stylesheet" href="/assets/css/styles.css" />
</head>
<body>
${renderHeader("journal")}

  <main class="doc-wrap">
    <div class="container-narrow">
      <div class="reader-bar no-print">
        <a class="btn btn-outline btn-sm" href="/journal/">
          &larr; <span class="lang-mm">ဂျာနယ်မာတိကာသို့</span><span class="lang-en">Back to Journal</span>
        </a>
        <div class="reader-controls">
          <button type="button" class="icon-btn" id="font-dec" title="Decrease font size">A-</button>
          <button type="button" class="icon-btn" id="font-inc" title="Increase font size">A+</button>
          <button type="button" class="icon-btn" id="sepia-toggle" title="Sepia reading mode">📜</button>
          <button type="button" class="icon-btn" id="share-article">🔗 <span class="lang-mm">မျှဝေ</span><span class="lang-en">Share</span></button>
          <button type="button" class="icon-btn" onclick="window.print()">🖨️ <span class="lang-mm">PDF / Print</span><span class="lang-en">Print / PDF</span></button>
        </div>
      </div>

      <article class="doc-card">
        <div class="article-meta-row" style="margin-bottom: 12px;">
          <span class="pill pill-gold">${cat.icon} <span class="lang-mm">${escapeHtml(cat.mm)}</span><span class="lang-en">${escapeHtml(cat.en)}</span></span>
          <span class="pill"><span class="lang-mm">${escapeHtml(article.issueTitleMm)}</span><span class="lang-en">${escapeHtml(article.issueTitleEn)}</span></span>
          <span>&bull; ${escapeHtml(article.date)}</span>
          <span>&bull; <span class="lang-mm">ဖတ်ရှုချိန် ${article.readMinutes} မိနစ်</span><span class="lang-en">${article.readMinutes} min read</span></span>
        </div>

        <h1 class="lang-mm" style="line-height: 1.4;">${escapeHtml(article.titleMm)}</h1>
        <h1 class="lang-en" style="line-height: 1.3;">${escapeHtml(article.titleEn || article.titleMm)}</h1>

        <p class="meta" style="margin-bottom: 22px;">
          <span class="lang-mm">ကလောင်ရှင် — <strong>${escapeHtml(article.authorMm)}</strong></span>
          <span class="lang-en">By <strong>${escapeHtml(article.authorEn || article.authorMm)}</strong></span>
        </p>

        <div class="article-prose lang-mm">
${mmHtml}
        </div>
        <div class="article-prose lang-en">
${enHtml}
        </div>

        <div class="author-box">
          <div class="author-avatar">✍️</div>
          <div>
            <div style="font-weight: 800; margin-bottom: 4px;">
              <span class="lang-mm">${escapeHtml(article.authorMm)}</span>
              <span class="lang-en">${escapeHtml(article.authorEn || article.authorMm)}</span>
            </div>
            <p class="meta lang-mm" style="margin: 0;">${escapeHtml(article.authorBioMm || "ပါဠိမာလာ ဂျာနယ် ပါဝင်ရေးသားသူ ကလောင်ရှင်")}</p>
            <p class="meta lang-en" style="margin: 0;">${escapeHtml(article.authorBioEn || "Contributing Author, Pali Mala Journal")}</p>
          </div>
        </div>
      </article>
    </div>
  </main>

${renderFooter()}

  <script src="/assets/js/site-config.js"></script>
  <script src="/assets/js/main.js"></script>
  <script>
    (function () {
      let fontSize = 1.03;
      const root = document.documentElement;
      const dec = document.getElementById("font-dec");
      const inc = document.getElementById("font-inc");
      const sepia = document.getElementById("sepia-toggle");
      const shareBtn = document.getElementById("share-article");

      if (dec) dec.addEventListener("click", () => {
        fontSize = Math.max(0.88, +(fontSize - 0.08).toFixed(2));
        root.style.setProperty("--reader-font-size", fontSize + "rem");
      });
      if (inc) inc.addEventListener("click", () => {
        fontSize = Math.min(1.42, +(fontSize + 0.08).toFixed(2));
        root.style.setProperty("--reader-font-size", fontSize + "rem");
      });
      if (sepia) sepia.addEventListener("click", () => {
        const cur = root.getAttribute("data-theme");
        root.setAttribute("data-theme", cur === "sepia" ? "light" : "sepia");
      });
      if (shareBtn) shareBtn.addEventListener("click", () => {
        const url = window.location.href;
        if (navigator.share) {
          navigator.share({ title: document.title, url }).catch(() => {});
        } else if (navigator.clipboard) {
          navigator.clipboard.writeText(url);
          alert(root.getAttribute("data-lang") === "mm" ? "ဆောင်းပါးလင့်ခ် ကူးယူပြီးပါပြီ။" : "Article link copied!");
        }
      });
    })();
  </script>
</body>
</html>
`;
}

function renderJournalIndex(articles) {
  const issues = [];
  const seenIssues = new Set();
  for (const a of articles) {
    if (!seenIssues.has(a.issue)) {
      seenIssues.add(a.issue);
      issues.push({ id: a.issue, mm: a.issueTitleMm, en: a.issueTitleEn });
    }
  }
  const latestIssue = issues[0] || { id: "2027-01", mm: "အတွဲ (၁)၊ အမှတ် (၁)", en: "Vol. 1, Issue 1" };

  const catButtons = [
    `<button type="button" class="cat-pill active" data-cat="all"><span class="lang-mm">အားလုံး (${articles.length})</span><span class="lang-en">All (${articles.length})</span></button>`,
    ...CATEGORIES.map((c) => {
      const count = articles.filter((a) => a.category === c.id).length;
      return `<button type="button" class="cat-pill" data-cat="${c.id}">${c.icon} <span class="lang-mm">${escapeHtml(c.mm)}</span><span class="lang-en">${escapeHtml(c.en)}</span>${count ? ` (${count})` : ""}</button>`;
    })
  ].join("\n          ");

  const issueOptions = [
    `<option value="all">All Issues / အမှတ်စဉ်အားလုံး</option>`,
    ...issues.map((iss) => `<option value="${escapeHtml(iss.id)}">${escapeHtml(iss.mm)} — ${escapeHtml(iss.en)}</option>`)
  ].join("\n            ");

  const cardsHtml = articles.map((a) => {
    const cat = CATEGORY_MAP[a.category] || CATEGORIES[0];
    const searchBlob = [a.titleMm, a.titleEn, a.authorMm, a.authorEn, a.excerptMm, a.excerptEn, cat.mm, cat.en].join(" ").toLowerCase();
    return `          <article class="card article-card" data-category="${escapeHtml(a.category)}" data-issue="${escapeHtml(a.issue)}" data-search="${escapeHtml(searchBlob)}">
            <div>
              <div class="article-meta-row">
                <span class="pill pill-gold">${cat.icon} <span class="lang-mm">${escapeHtml(cat.mm)}</span><span class="lang-en">${escapeHtml(cat.en)}</span></span>
                <span class="pill"><span class="lang-mm">${escapeHtml(a.issueTitleMm)}</span><span class="lang-en">${escapeHtml(a.issueTitleEn)}</span></span>
              </div>
              <a class="article-title-link" href="/journal/articles/${escapeHtml(a.slug)}.html">
                <span class="lang-mm">${escapeHtml(a.titleMm)}</span>
                <span class="lang-en">${escapeHtml(a.titleEn || a.titleMm)}</span>
              </a>
              <p class="lang-mm">${escapeHtml(a.excerptMm)}</p>
              <p class="lang-en">${escapeHtml(a.excerptEn || a.excerptMm)}</p>
            </div>
            <div style="display: flex; align-items: center; justify-content: space-between; gap: 10px; padding-top: 10px; border-top: 1px dashed var(--border);">
              <span class="meta">
                <span class="lang-mm">${escapeHtml(a.authorMm)} &bull; ${a.readMinutes} မိနစ်</span>
                <span class="lang-en">${escapeHtml(a.authorEn || a.authorMm)} &bull; ${a.readMinutes} min</span>
              </span>
              <a class="btn btn-outline btn-sm" href="/journal/articles/${escapeHtml(a.slug)}.html">
                <span class="lang-mm">ဖတ်ရှုရန် &rarr;</span>
                <span class="lang-en">Read &rarr;</span>
              </a>
            </div>
          </article>`;
  }).join("\n");

  return `<!DOCTYPE html>
<html lang="my" data-lang="mm">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Pali Mala Journal (ပါဠိမာလာ ဂျာနယ်) | Pali Mala Family</title>
  <meta name="description" content="Monthly digital Pāḷi Journal featuring Pāḷi essays, stories, grammar, teaching methods, gāthā composition, usage, and interviews." />
  <link rel="icon" type="image/png" href="/assets/img/pali-bank-logo.png" />
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700;800&display=swap" rel="stylesheet" />
  <link rel="stylesheet" href="/assets/css/styles.css" />
</head>
<body>
${renderHeader("journal")}

  <main>
    <section class="hero" style="padding-bottom: 24px;">
      <div class="container">
        <div class="eyebrow">
          <span>📰</span>
          <span class="lang-mm">လစဉ်ထုတ် ဒစ်ဂျစ်တယ် ပါဠိစာပေဂျာနယ်</span>
          <span class="lang-en">Monthly Digital Pāḷi Literature &amp; Study Journal</span>
        </div>

        <h1 class="lang-mm">
          <span class="accent">ပါဠိမာလာ ဂျာနယ်</span> (Pali Mala Journal)
        </h1>
        <h1 class="lang-en">
          <span class="accent">Pali Mala Journal</span>
        </h1>

        <p class="hero-lead lang-mm" style="max-width: 740px;">
          ပါဠိစာပေမြတ်နိုးကြသော ရဟန်းမိတ်ဆွေ၊ လူမိတ်ဆွေ ပညာရှင်များ စုပေါင်းရေးသားတင်ဆက်သည့် လစဉ်ထုတ် ပါဠိစာတမ်း၊ ပါဠိပုံပြင်၊ သဒ္ဒါ၊ သင်ကြားနည်း၊ ဂါထာရေးဖွဲ့နည်းနှင့် တွေ့ဆုံမေးမြန်းခန်းများ။
        </p>
        <p class="hero-lead lang-en" style="max-width: 740px;">
          A collaborative monthly Pāḷi journal by monastic and lay contributors — featuring Pāḷi essays, stories, grammar insights, teaching methodologies, gāthā composition, usage notes, and interviews.
        </p>

        <div class="issue-banner">
          <div>
            <span class="pill pill-green" style="margin-bottom: 8px;">
              <span class="lang-mm">နောက်ဆုံးထွက် အမှတ်စဉ်</span>
              <span class="lang-en">Latest Issue</span>
            </span>
            <h3 style="margin: 4px 0 4px;">
              <span class="lang-mm">${escapeHtml(latestIssue.mm)}</span>
              <span class="lang-en">${escapeHtml(latestIssue.en)}</span>
            </h3>
            <p class="meta lang-mm" style="margin: 0;">အွန်လိုင်းမှ အခမဲ့ဖတ်ရှုနိုင်ပြီး ဆောင်းပါးတိုင်းကို PDF / Print ထုတ်ယူနိုင်ပါသည်။</p>
            <p class="meta lang-en" style="margin: 0;">Read free online with Sepia/Dark reader modes and clean Print/PDF export.</p>
          </div>
          <a class="btn btn-primary btn-sm" href="#submit-manuscript">
            ✍️ <span class="lang-mm">စာမူပေးပို့ရန်</span><span class="lang-en">Submit an Article</span>
          </a>
        </div>
      </div>
    </section>

    <section class="section section-alt">
      <div class="container">
        <div class="journal-toolbar">
          <input type="search" id="journal-search" class="journal-search" placeholder="ရှာဖွေရန် / Search title, author, Pāḷi..." />
          <select id="issue-filter" class="journal-select" aria-label="Filter by Issue">
            ${issueOptions}
          </select>
        </div>

        <div class="cat-pills" id="cat-pills">
          ${catButtons}
        </div>

        <div class="grid-2" id="articles-grid">
${cardsHtml}
        </div>

        <p id="empty-state" class="meta" style="display: none; text-align: center; padding: 32px 0;">
          <span class="lang-mm">ဤအခန်းကဏ္ဍတွင် စာမူများ မကြာမီ ထည့်သွင်းဖော်ပြပါမည်။</span>
          <span class="lang-en">Articles in this section will be published soon.</span>
        </p>
      </div>
    </section>

    <section id="submit-manuscript" class="section">
      <div class="container">
        <div class="card" style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 20px;">
          <div style="max-width: 640px;">
            <h3 class="lang-mm">✍️ ပါဠိမာလာ ဂျာနယ်သို့ စာမူပေးပို့လိုပါသလား?</h3>
            <h3 class="lang-en">✍️ Contribute to Pali Mala Journal</h3>
            <p class="lang-mm">
              ပါဠိစာတမ်း၊ ပါဠိပုံပြင်၊ သဒ္ဒါ၊ သင်ကြားနည်း၊ ဂါထာရေးဖွဲ့နည်းနှင့် ပါဠိစကားပြောဆောင်းပါးများ ပါဝင်ရေးသားလိုသော ရဟန်း/လူ ကလောင်ရှင်များ အီးမေးလ်မှတစ်ဆင့် စာမူပေးပို့နိုင်ပါသည်။
            </p>
            <p class="lang-en">
              We warmly welcome Pāḷi essays, stories, grammar studies, teaching tips, and gāthā articles from monastic and lay contributors in Myanmar, English, or Pāḷi.
            </p>
          </div>
          <a class="btn btn-primary" href="mailto:palimalafamily@gmail.com?subject=Pali%20Mala%20Journal%20Manuscript%20Submission">
            ✉️ <span class="lang-mm">စာမူပေးပို့ရန် (Email)</span><span class="lang-en">Submit via Email</span>
          </a>
        </div>
      </div>
    </section>
  </main>

${renderFooter()}

  <script src="/assets/js/site-config.js"></script>
  <script src="/assets/js/main.js"></script>
  <script>
    (function () {
      const searchInput = document.getElementById("journal-search");
      const issueSelect = document.getElementById("issue-filter");
      const catPills = document.querySelectorAll("#cat-pills .cat-pill");
      const cards = document.querySelectorAll("#articles-grid .article-card");
      const emptyState = document.getElementById("empty-state");
      let activeCat = "all";

      function applyFilters() {
        const q = (searchInput ? searchInput.value : "").trim().toLowerCase();
        const iss = issueSelect ? issueSelect.value : "all";
        let visible = 0;

        cards.forEach((card) => {
          const matchCat = activeCat === "all" || card.dataset.category === activeCat;
          const matchIss = iss === "all" || card.dataset.issue === iss;
          const matchQ = !q || (card.dataset.search || "").includes(q);
          const show = matchCat && matchIss && matchQ;
          card.style.display = show ? "" : "none";
          if (show) visible++;
        });

        if (emptyState) emptyState.style.display = visible === 0 ? "block" : "none";
      }

      catPills.forEach((pill) => {
        pill.addEventListener("click", () => {
          catPills.forEach((p) => p.classList.remove("active"));
          pill.classList.add("active");
          activeCat = pill.dataset.cat || "all";
          applyFilters();
        });
      });

      if (searchInput) searchInput.addEventListener("input", applyFilters);
      if (issueSelect) issueSelect.addEventListener("change", applyFilters);
    })();
  </script>
</body>
</html>
`;
}

// Main build
fs.mkdirSync(outArticlesDir, { recursive: true });
const mdFiles = fs.existsSync(contentDir)
  ? fs.readdirSync(contentDir).filter((f) => f.endsWith(".md")).sort()
  : [];

const articles = [];
for (const file of mdFiles) {
  const raw = fs.readFileSync(path.join(contentDir, file), "utf8");
  const { meta, body } = parseFrontmatter(raw);
  const parts = body.split(/\r?\n<!--\s*EN\s*-->\r?\n/);
  const bodyMm = (parts[0] || "").trim();
  const bodyEn = (parts[1] || "").trim();
  const slug = meta.slug || file.replace(/\.md$/, "");

  const article = {
    slug,
    titleMm: meta.titleMm || meta.title || slug,
    titleEn: meta.titleEn || meta.title || meta.titleMm || slug,
    issue: meta.issue || "2027-01",
    issueTitleMm: meta.issueTitleMm || "အတွဲ (၁)၊ အမှတ် (၁)",
    issueTitleEn: meta.issueTitleEn || "Vol. 1, Issue 1",
    category: meta.category || "essays",
    authorMm: meta.authorMm || meta.author || "ပါဠိမာလာ အယ်ဒီတာအဖွဲ့",
    authorEn: meta.authorEn || meta.author || "Pali Mala Editorial Team",
    authorBioMm: meta.authorBioMm || "",
    authorBioEn: meta.authorBioEn || "",
    date: meta.date || "2027-01-02",
    excerptMm: meta.excerptMm || "",
    excerptEn: meta.excerptEn || meta.excerptMm || "",
    readMinutes: estimateMinutes(bodyMm + " " + bodyEn),
    bodyMm,
    bodyEn
  };

  articles.push(article);
  fs.writeFileSync(path.join(outArticlesDir, `${slug}.html`), renderArticlePage(article), "utf8");
}

// Sort newest first
articles.sort((a, b) => (b.date || "").localeCompare(a.date || ""));

fs.writeFileSync(outJournalIndex, renderJournalIndex(articles), "utf8");
fs.writeFileSync(
  outJournalJson,
  JSON.stringify(
    {
      journalNameMm: "ပါဠိမာလာ ဂျာနယ်",
      journalNameEn: "Pali Mala Journal",
      updatedAt: new Date().toISOString(),
      categories: CATEGORIES,
      articles: articles.map(({ bodyMm, bodyEn, ...summary }) => ({
        ...summary,
        url: `/journal/articles/${summary.slug}.html`
      }))
    },
    null,
    2
  ),
  "utf8"
);

console.log(`Built Pali Mala Journal: ${articles.length} article(s) -> website/journal/`);
