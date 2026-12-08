/* Melfi etkileşim prototipi: kabuk, görünümler ve davranışlar. Veriler data.js'ten gelir. */
(() => {
  const D = window.MelfiData;
  const { TODAY } = D;
  const AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
  const AY_K = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
  const GUNLER = ['Pazar', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi'];
  const MINUS = '−';
  const IC = { ozet: 0xe1c1, hareketler: 0xe24a, cuzdan: 0xe204, butce: 0xe06b, tekrarlayanlar: 0xe146, ayarlar: 0xe29a,
    search: 0xe151, plus: 0xe13d, x: 0xe1b2, left: 0xe06e, right: 0xe06f, down: 0xe06d, check: 0xe06c, alert: 0xe193,
    info: 0xe077, trash: 0xe18d, pencil: 0xe1f9, copy: 0xe09e, download: 0xe0b2, file: 0xe0cc, sheet: 0xe326, clip: 0xe225,
    grip: 0xe0eb, menu: 0xe115, back: 0xe048, card: 0xe0aa, bank: 0xe23a, wallet: 0xe204, sort: 0xe37d, del: 0xe0ae,
    sun: 0xe178, moon: 0xe11e, monitor: 0xe11d, bell: 0xe059, retry: 0xe145, cal: 0xe063 };
  const ROUTES = [
    { id: 'ozet', label: 'Özet' }, { id: 'hareketler', label: 'Hareketler' }, { id: 'cuzdan', label: 'Cüzdan' },
    { id: 'butce', label: 'Bütçe' }, { id: 'tekrarlayanlar', label: 'Tekrarlayanlar' }, { id: 'ayarlar', label: 'Ayarlar' },
  ];
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const EASE = 'cubic-bezier(0.32, 0.72, 0, 1)', T = 220;
  // runs fn once when an animation ends, with a timer as a fallback so state never waits on a frame
  const after = (anim, ms, fn) => { let done = false; const run = () => { if (!done) { done = true; fn(); } }; if (anim) anim.finished.then(run, run); setTimeout(run, ms + 40); };

  /* ---------- state ---------- */
  const S = {
    route: 'ozet', params: {},
    rows: D.movements.map((r) => ({ ...r })),
    cards: D.cards.map((c) => ({ ...c })),
    loans: D.loans.map((l) => ({ ...l })),
    recurring: D.recurring.map((r) => ({ ...r, paused: false, override: null })),
    installments: D.installments.map((i) => ({ ...i })),
    budgets: Object.fromEntries(D.categories.filter((c) => c.budget).map((c) => [c.id, c.budget])),
    ozetMonth: { y: TODAY.y, m: TODAY.m }, hMonth: { y: TODAY.y, m: TODAY.m },
    kpi: 'net', filter: { type: 'tumu', cats: [], q: '' }, expanded: null,
    selectedCard: 'bonus', walletTab: 'kartlar', sortMode: false,
    ruleOpen: null, theme: localStorage.getItem('melfi-tema') || 'koyu', reminder: true,
    mode: new URLSearchParams(location.search).get('durum') || 'normal', // normal | bos | yukleniyor | hata
    layout: 'wide', editingLimit: null, savedStamp: null,
  };
  let rollPrev = {}, animateRoll = false, seq = 1000;
  const cat = (id) => D.categories.find((c) => c.id === id) || D.categories.find((c) => c.id === 'diger');
  const srcName = (id) => (S.cards.find((c) => c.id === id) || {}).short || (D.accounts.find((a) => a.id === id) || {}).short || '';
  const srcFull = (id) => { const c = S.cards.find((x) => x.id === id); return c ? `${c.name} ·· ${c.last4}` : (D.accounts.find((a) => a.id === id) || {}).name || ''; };
  const data = {
    rows: () => (S.mode === 'bos' ? [] : S.rows),
    cards: () => (S.mode === 'bos' ? [] : S.cards),
    loans: () => (S.mode === 'bos' ? [] : S.loans),
    recurring: () => (S.mode === 'bos' ? [] : S.recurring),
    installments: () => (S.mode === 'bos' ? [] : S.installments),
    budgets: () => (S.mode === 'bos' ? {} : S.budgets),
  };
  const month = (y, m) => data.rows().filter((r) => r.y === y && r.m === m);
  const isCurrent = (mo) => mo.y === TODAY.y && mo.m === TODAY.m;
  const isFuture = (mo) => mo.y > TODAY.y || (mo.y === TODAY.y && mo.m > TODAY.m);
  const prevM = (mo) => (mo.m === 0 ? { y: mo.y - 1, m: 11 } : { y: mo.y, m: mo.m - 1 });
  const nextM = (mo) => (mo.m === 11 ? { y: mo.y + 1, m: 0 } : { y: mo.y, m: mo.m + 1 });
  const hasData = (mo) => S.rows.some((r) => r.y === mo.y && r.m === mo.m);
  const dateLabel = (o) => `${o.d} ${AYLAR[o.m]}`;
  const weekday = (o) => GUNLER[new Date(o.y, o.m, o.d).getDay()];

  /* ---------- format ---------- */
  const nf = new Intl.NumberFormat('tr-TR', { maximumFractionDigits: 2 });
  const tl = (v) => '₺' + nf.format(Math.abs(v));
  const sgn = (v) => (v > 0 ? '+' : v < 0 ? MINUS : '') + tl(v);
  const esc = (v) => String(v).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
  const ic = (code, label) => `<i class="ic" aria-hidden="true">&#x${code.toString(16)};</i>${label ? `<span class="sr">${esc(label)}</span>` : ''}`;
  const roll = (key, value, text) => `<span class="num" data-roll="${key}" data-v="${value}">${text}</span>`;
  const sk = (w, h) => `<span class="sk" style="width:${w};height:${h}px"></span>`;
  const amountOf = (r) => (r.type === 'gelir' ? `<span class="amt in">${sgn(r.amount)}</span>` : r.type === 'odeme' ? `<span class="amt xfer">${tl(r.amount)}</span>` : `<span class="amt">${sgn(-r.amount)}</span>`);
  const disc = (code) => `<span class="disc">${ic(code)}</span>`;

  /* ---------- shell ---------- */
  const app = document.getElementById('app');
  const layoutOf = () => (innerWidth >= 1101 ? 'wide' : innerWidth >= 641 ? 'mid' : 'phone');
  const logoSrc = () => (S.theme === 'acik' || (S.theme === 'sistem' && matchMedia('(prefers-color-scheme: light)').matches) ? 'logo/melik-symbol-cobalt.svg' : 'logo/melik-symbol-small-dark.svg');
  const brand = () => `<div class="brand"><img src="${logoSrc()}" alt="" width="26" height="26"><div><b>Melfi</b><span>Kişisel · ${AYLAR[TODAY.m]} ${TODAY.y}</span></div></div>`;
  const navLink = (r) => `<a class="nav-link" href="#/${r.id}" ${S.route === r.id ? 'aria-current="page"' : ''}>${ic(IC[r.id])}<span>${r.label}</span></a>`;

  function renderShell() {
    S.layout = layoutOf();
    if (S.layout === 'wide') {
      app.innerHTML = `<div class="shell wide"><aside class="side" aria-label="Gezinme">${brand()}
        <button class="btn primary" type="button" data-act="quick" aria-keyshortcuts="Meta+N N"><span>${ic(IC.plus)} Ekle</span><kbd>⌘N</kbd></button>
        <nav class="nav">${ROUTES.filter((r) => r.id !== 'ayarlar').map(navLink).join('')}</nav>
        <div class="bottom"><button class="nav-link" type="button" data-act="palette" style="border:0;background:none;width:100%;text-align:left">${ic(IC.search)}<span>Ara</span><span class="notice" style="margin-left:auto">⌘K</span></button>${navLink(ROUTES[5])}</div>
      </aside><main class="main" id="main" tabindex="-1"></main></div>`;
    } else {
      const tabs = ['ozet', 'hareketler', null, 'cuzdan', 'ayarlar'];
      app.innerHTML = `<div class="shell ${S.layout}"><header class="topbar">${brand()}
          <button class="icon-btn" type="button" data-act="palette" aria-label="Ara">${ic(IC.search)}</button>
          ${S.layout === 'mid' ? `<button class="btn primary" type="button" data-act="quick">${ic(IC.plus)} Ekle</button><button class="icon-btn" type="button" data-act="menu" aria-label="Menü" aria-expanded="false">${ic(IC.menu)}</button>` : ''}
        </header><main class="main" id="main" tabindex="-1"></main>
        ${S.layout === 'phone' ? `<nav class="tabbar" aria-label="Sekmeler">${tabs.map((t) => (t ? `<a class="tab-link" href="#/${t}" ${S.route === t || (t === 'ozet' && S.route === 'butce') || (t === 'cuzdan' && S.route === 'tekrarlayanlar') ? 'aria-current="page"' : ''}>${ic(IC[t])}<span>${ROUTES.find((r) => r.id === t).label}</span></a>` : `<div class="tab-plus"><button type="button" data-act="quick" aria-label="Hızlı giriş">${ic(IC.plus)}</button></div>`)).join('')}<span class="tab-ind" aria-hidden="true"></span></nav>` : ''}
      </div>`;
    }
    if (new URLSearchParams(location.search).has('dev')) devPanel();
  }
  function syncNav() {
    document.querySelectorAll('.nav-link[href], .tab-link').forEach((a) => {
      const id = a.getAttribute('href').slice(2);
      const on = id === S.route || (S.layout === 'phone' && ((id === 'ozet' && S.route === 'butce') || (id === 'cuzdan' && S.route === 'tekrarlayanlar')));
      if (on) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current');
    });
    const ind = document.querySelector('.tab-ind'), cur = document.querySelector('.tab-link[aria-current]');
    if (ind && cur) { ind.style.width = cur.offsetWidth * 0.4 + 'px'; ind.style.transform = `translateX(${cur.offsetLeft + cur.offsetWidth * 0.3}px)`; }
  }

  /* ---------- router ---------- */
  function parseHash() {
    const h = location.hash.replace(/^#\/?/, ''); const [path, qs] = h.split('?');
    const id = ROUTES.some((r) => r.id === path) ? path : 'ozet';
    return { id, params: Object.fromEntries(new URLSearchParams(qs || '')) };
  }
  function onRoute(first) {
    const { id, params } = parseHash(); const changed = id !== S.route;
    S.route = id; S.params = params;
    if (id === 'hareketler') {
      if (params.tur) S.filter = { type: params.tur, cats: [], q: '' };
      if (params.kategori) S.filter = { type: 'tumu', cats: [params.kategori], q: '' };
      if (params.ay) { const [y, m] = params.ay.split('-').map(Number); S.hMonth = { y, m }; }
      if (params.ac) S.expanded = params.ac;
    }
    closeOverlays();
    render();
    syncNav();
    const main = document.getElementById('main');
    if (!first && changed) { scrollTo(0, 0); if (!reduced()) main.animate([{ opacity: 0, transform: 'translateY(6px)' }, { opacity: 1, transform: 'none' }], { duration: T, easing: EASE }); main.focus({ preventScroll: true }); }
    if (params.ekle) setTimeout(() => openSheet({ mode: params.ekle === 'odeme' ? 'odeme' : undefined }), 0);
    if (S.expanded && id === 'hareketler') { const el = document.querySelector(`[data-row="${S.expanded}"]`); if (el) el.scrollIntoView({ block: 'center' }); }
  }
  addEventListener('hashchange', () => onRoute(false));
  addEventListener('resize', () => { if (layoutOf() !== S.layout) { renderShell(); render(); syncNav(); } else syncNav(); });
  addEventListener('scroll', () => { const t = document.querySelector('.topbar'); if (t) t.classList.toggle('scrolled', scrollY > 2); }, { passive: true });

  /* ---------- render ---------- */
  const VIEWS = {};
  function render() {
    const main = document.getElementById('main'); if (!main) return;
    rollPrev = {}; main.querySelectorAll('[data-roll]').forEach((el) => { rollPrev[el.dataset.roll] = +el.dataset.v; });
    document.title = `${ROUTES.find((r) => r.id === S.route).label} · Melfi`;
    main.innerHTML = `<div class="column">${VIEWS[S.route]()}</div>`;
    (AFTER[S.route] || (() => {}))();
    runRolls();
  }
  function runRolls() {
    if (!animateRoll) return; animateRoll = false;
    document.querySelectorAll('[data-roll]').forEach((el) => {
      const from = rollPrev[el.dataset.roll], to = +el.dataset.v;
      if (from == null || from === to || reduced()) return;
      const final = el.textContent, signed = /^[+−]/.test(final), t0 = performance.now();
      const step = (now) => { const p = Math.min(1, (now - t0) / 240), e = 1 - Math.pow(1 - p, 3), v = Math.round(from + (to - from) * e);
        el.textContent = p < 1 ? (signed ? sgn(v) : (v < 0 ? MINUS : '') + tl(v)) : final; if (p < 1) requestAnimationFrame(step); };
      requestAnimationFrame(step);
    });
  }
  const titleRow = (h1, sub, actions = '') => `<div class="title-row"><div><h1>${h1}</h1>${sub ? `<div class="sub">${sub}</div>` : ''}</div><div class="title-actions">${actions}<span class="notice">Örnek veri: ${AYLAR[TODAY.m]} ${TODAY.y}</span></div></div>`;
  const monthSwitch = (which, mo) => `<div class="monthsw"><button class="icon-btn" type="button" data-act="month" data-which="${which}" data-dir="-1" aria-label="Önceki ay" aria-keyshortcuts="[">${ic(IC.left)}</button><button class="mlabel" type="button" data-act="month-pick" data-which="${which}" aria-haspopup="dialog">${AYLAR[mo.m]} ${mo.y}</button><button class="icon-btn" type="button" data-act="month" data-which="${which}" data-dir="1" aria-label="Sonraki ay" aria-keyshortcuts="]">${ic(IC.right)}</button></div>`;
  const errBlock = (what) => `<div class="err" role="status"><span>${ic(IC.info)}${what} yüklenemedi. Son güncel: 28 Kas 09:14.</span><button class="link-btn" type="button" data-act="retry">Tekrar dene</button></div>`;
  const skRows = (n, h = 56) => `<div class="list">${Array.from({ length: n }, () => `<div class="mrow" style="min-height:${h}px">${sk('36px', 36)}<span style="display:grid;gap:6px">${sk('60%', 14)}${sk('35%', 12)}</span>${sk('64px', 14)}</div>`).join('')}</div>`;

  /* ---------- Özet ---------- */
  function finding() {
    const due = data.cards().filter((c) => c.debt > 0).map((c) => ({ c, days: D.dayDiff(TODAY, c.due) })).filter((x) => x.days >= 0 && x.days <= 5).sort((a, b) => a.days - b.days)[0];
    if (due) return { text: `${due.c.short} kartının son ödemesine ${due.days === 0 ? 'bugün son gün' : due.days + ' gün kaldı'}: ${tl(due.c.debt)} borç.`, act: `<button class="link-btn" type="button" data-act="quick" data-mode="odeme" data-card="${due.c.id}">Ödeme gir</button>` };
    const over = budgetRows(S.ozetMonth).find((b) => b.spent > b.limit);
    if (over) return { text: `${over.name} bütçesi ${tl(over.spent - over.limit)} aştı.`, act: `<a class="link-btn" href="#/hareketler?kategori=${over.id}">Hareketleri gör</a>` };
    const rows = month(S.ozetMonth.y, S.ozetMonth.m);
    if (!rows.length) return { text: 'Bu ay henüz hareket yok.', act: `<button class="link-btn" type="button" data-act="quick">İlkini ekle</button>` };
    const t = D.totals(rows); return { text: `Bu ay net ${sgn(t.net)}.`, act: '' };
  }
  function monthStats(mo) {
    const rows = month(mo.y, mo.m), cur = isCurrent(mo), days = isFuture(mo) ? 0 : cur ? TODAY.d : D.daysIn(mo.y, mo.m);
    const pm = prevM(mo), prows = month(pm.y, pm.m), havePrev = hasData(pm) && S.mode !== 'bos';
    const pdays = Math.min(days, D.daysIn(pm.y, pm.m));
    const t = D.totals(D.upTo(rows, days)), tp = havePrev && days > 0 ? D.totals(D.upTo(prows, pdays)) : null;
    return { rows, days, t, tp, pm, pdays };
  }
  const KPIS = [{ id: 'net', label: 'Net', good: 1 }, { id: 'gelen', label: 'Gelen', good: 1 }, { id: 'giden', label: 'Giden', good: -1 }];
  const deltaHtml = (k, st) => {
    if (!st.tp) return `<div class="delta"><span class="zero">·</span> <span>${AY_K[st.pm.m]} verisi yok</span></div>`;
    const d = st.t[k.id] - st.tp[k.id]; const cls = d === 0 ? '' : d * k.good > 0 ? 'good' : 'bad';
    return `<div class="delta"><span class="${cls} num">${sgn(d)}</span> <span>${AYLAR[st.pm.m]}'in aynı gününe göre</span></div>`;
  };
  VIEWS.ozet = () => {
    const mo = S.ozetMonth, st = monthStats(mo), f = finding(), M = S.mode;
    const sub = M === 'yukleniyor' ? sk('320px', 14) : `<span>${esc(f.text)}</span>${f.act}`;
    const head = titleRow('Özet', sub, monthSwitch('ozet', mo)); // quick entry lives in the shell: sidebar Ekle, top bar Ekle or the tab bar +
    let body;
    if (M === 'hata') body = `<section class="panel span-12" aria-labelledby="h-ay"><header><h2 id="h-ay">${AYLAR[mo.m]}</h2></header>${errBlock('Ay toplamı')}</section>`;
    else {
      const kp = KPIS.map((k, i) => `<button class="kpi ${i === 0 ? 'lead' : ''}" role="tab" type="button" id="kt-${k.id}" aria-selected="${S.kpi === k.id}" aria-controls="ay-chart" data-act="kpi" data-k="${k.id}" tabindex="${S.kpi === k.id ? 0 : -1}">
        <div class="kpi-label">${k.label}</div><div class="kpi-value">${M === 'yukleniyor' ? sk('140px', i === 0 ? 30 : 24) : roll('k-' + k.id, k.id === 'giden' ? st.t.giden : st.t[k.id], k.id === 'net' ? (st.t.net < 0 ? MINUS : '') + tl(st.t.net) : tl(st.t[k.id]))}</div>${M === 'yukleniyor' ? '' : deltaHtml(k, st)}</button>`).join('');
      const k = KPIS.find((x) => x.id === S.kpi);
      const tbl = st.tp ? `<table class="cmp"><thead><tr><th></th><th class="n">${AY_K[mo.m]}</th><th class="n">${AY_K[st.pm.m]} ${st.pdays}</th><th class="n">Fark</th></tr></thead><tbody>${KPIS.map((x) => { const d = st.t[x.id] - st.tp[x.id]; return `<tr><td>${x.label}</td><td class="n">${tl(st.t[x.id])}</td><td class="n">${tl(st.tp[x.id])}</td><td class="n ${d === 0 ? 'zero' : d * x.good > 0 ? 'good' : 'bad'}">${sgn(d)}</td></tr>`; }).join('')}</tbody></table><p class="cmp-note">${AYLAR[st.pm.m]}'in aynı günü (${st.pdays} ${AYLAR[st.pm.m]}) ile karşılaştırma.</p>`
        : `<table class="cmp"><thead><tr><th></th><th class="n">${AY_K[mo.m]}</th><th class="n">${AY_K[st.pm.m]}</th></tr></thead><tbody>${KPIS.map((x) => `<tr><td>${x.label}</td><td class="n">${tl(st.t[x.id])}</td><td class="n zero">·</td></tr>`).join('')}</tbody></table><p class="cmp-note">${AYLAR[st.pm.m]} için kayıt yok.</p>`;
      const zero = !st.rows.length;
      body = `<section class="panel span-12" aria-labelledby="h-ay"><header><h2 id="h-ay">${AYLAR[mo.m]} ${mo.y}${isCurrent(mo) ? `<span class="meta">${TODAY.d} ${AYLAR[TODAY.m]} itibarıyla</span>` : ''}</h2><a class="link-btn card-link" href="#/hareketler?tur=${k.id === 'gelen' ? 'gelir' : k.id === 'giden' ? 'gider' : 'tumu'}&ay=${mo.y}-${mo.m}">Hareketlerde gör</a></header>
        <div class="kpis" role="tablist" aria-label="Ay toplamları">${kp}<span class="kpi-rule" aria-hidden="true"></span></div>
        <div class="month-body"><div><div class="chart-head"><h3>${k.label}, gün gün birikimli</h3><div id="ay-legend"></div></div>
          ${M === 'yukleniyor' ? sk('100%', 180) : `<div class="chart" id="ay-chart" role="tabpanel" aria-labelledby="kt-${k.id}"></div>`}
          ${zero && M !== 'yukleniyor' ? `<div class="empty" style="margin-top:10px"><p>Bu ay henüz hareket yok. İlkini ekle.</p><button class="btn primary" type="button" data-act="quick">${ic(IC.plus)} Ekle</button></div>` : ''}</div>
          <div>${M === 'yukleniyor' ? skRows(3, 36) : tbl}</div></div></section>`;
    }
    return head + `<div class="grid top">${body}${ozetButce()}${ozetBugun()}${ozetKartlar()}</div>`;
  };
  function budgetRows(mo) {
    const rows = month(mo.y, mo.m), B = data.budgets();
    return Object.entries(B).map(([id, limit]) => { const spent = rows.filter((r) => r.cat === id && r.type === 'gider').reduce((a, r) => a + r.amount, 0); return { id, name: cat(id).name, icon: cat(id).icon, limit, spent, ratio: spent / limit }; })
      .sort((a, b) => b.ratio - a.ratio);
  }
  const budgetPill = (b) => (b.spent > b.limit ? `<span class="pill neg">${ic(IC.alert)}${tl(b.spent - b.limit)} aştı</span>` : b.ratio >= 0.85 ? `<span class="pill warn">${ic(IC.alert)}%${Math.round(b.ratio * 100)} doldu</span>` : '');
  const meterHtml = (ratio) => { const r = Math.min(ratio, 1); const over = ratio > 1 ? Math.min(ratio - 1, 0.3) : 0; return `<span class="meter" role="presentation"><span style="width:${(r / (1 + over)) * 100}%"></span>${over ? `<span class="over" style="left:${(1 / (1 + over)) * 100}%;width:${(over / (1 + over)) * 100}%"></span>` : ''}</span>`; };
  function ozetButce() {
    const M = S.mode, rows = budgetRows(S.ozetMonth).slice(0, 4);
    let inner;
    if (M === 'hata') inner = errBlock('Bütçeler'); else if (M === 'yukleniyor') inner = skRows(4);
    else if (!rows.length) inner = `<div class="empty"><p>Henüz bütçe yok. Bir kategoriye sınır koy.</p><a class="btn" href="#/butce">Bütçe ekle</a></div>`;
    else inner = `<div class="list">${rows.map((b) => `<a class="brow press rowhit" href="#/hareketler?kategori=${b.id}&ay=${S.ozetMonth.y}-${S.ozetMonth.m}">${disc(b.icon)}<span class="bname"><span>${b.name}</span>${budgetPill(b)}</span><span class="figs">${roll('b-' + b.id, b.spent, `<b>${tl(b.spent)}</b>`)}<small>/ ${tl(b.limit)}${b.spent <= b.limit && b.ratio < 0.85 ? '' : ''}</small></span>${meterHtml(b.ratio)}</a>`).join('')}</div>`;
    return `<section class="panel span-4 ozet-butce" aria-labelledby="h-bt"><header><h2 id="h-bt">Bütçe</h2><a class="link-btn card-link" href="#/butce">Tümü</a></header>${inner}</section>`;
  }
  function ozetBugun() {
    const M = S.mode, rows = data.rows().filter((r) => r.y === TODAY.y && r.m === TODAY.m && r.d === TODAY.d);
    const tot = rows.reduce((a, r) => a + (r.type === 'gelir' ? r.amount : r.type === 'gider' ? -r.amount : 0), 0);
    let inner;
    if (M === 'hata') inner = errBlock('Bugünün hareketleri'); else if (M === 'yukleniyor') inner = skRows(2);
    else if (!rows.length) { const prev = data.rows().filter((r) => r.y === TODAY.y && r.m === TODAY.m && r.d < TODAY.d).sort((a, b) => b.d - a.d)[0];
      inner = `<div class="empty"><p>Bugün bir şey girmedin.</p><button class="btn primary" type="button" data-act="quick">${ic(IC.plus)} Ekle</button>${prev ? `<span class="notice">Son giriş: ${esc(prev.name)} ${sgn(prev.type === 'gelir' ? prev.amount : -prev.amount)}, ${dateLabel(prev)}</span>` : ''}</div>`; }
    else inner = `<div class="list" id="bugun-list">${rows.slice().reverse().slice(0, 4).map((r) => `<a class="mrow press" href="#/hareketler?ac=${r.id}" data-row="${r.id}">${disc(cat(r.cat).icon)}<span><span class="mname">${esc(r.name)}</span><span class="msub">${cat(r.cat).name} · ${srcName(r.src)}</span></span>${amountOf(r)}</a>`).join('')}</div>`;
    const wk = week();
    if (M === 'normal' || M === 'bos') inner += `<div class="week"><div class="chart-head"><h3>Son 7 gün</h3><span class="num">${tl(wk.values.reduce((a, v) => a + v, 0))} giden</span></div><div class="chart" id="week-chart"></div></div>`;
    return `<section class="panel span-4 ozet-bugun" aria-labelledby="h-bg"><header><h2 id="h-bg">Bugün<span class="meta">${weekday(TODAY)}, ${dateLabel(TODAY)}${rows.length && M === 'normal' ? ` · ${roll('bugun', tot, sgn(tot))}` : ''}</span></h2>${rows.length && M === 'normal' ? `<button class="btn" type="button" data-act="quick">${ic(IC.plus)} Ekle</button>` : ''}</header>${inner}</section>`;
  }
  function week() {
    const days = Array.from({ length: 7 }, (_, k) => { const dt = new Date(TODAY.y, TODAY.m, TODAY.d - 6 + k); return { y: dt.getFullYear(), m: dt.getMonth(), d: dt.getDate() }; });
    return { labels: days.map((o) => (D.dayDiff(o, TODAY) === 0 ? 'Bugün' : `${o.d} ${AY_K[o.m]}`)), values: days.map((o) => data.rows().filter((r) => r.y === o.y && r.m === o.m && r.d === o.d && r.type === 'gider').reduce((a, r) => a + r.amount, 0)) };
  }
  function dueLine(c) {
    const days = D.dayDiff(TODAY, c.due);
    if (c.debt > 0 && days >= 0 && days <= 5) return `<span class="pill warn">${ic(IC.alert)}Son ödemeye ${days} gün · ${dateLabel(c.due)}</span>`;
    return `<span>Son ödeme ${dateLabel(c.due)}</span>`;
  }
  function ozetKartlar() {
    const M = S.mode, cs = data.cards(), ls = data.loans();
    let inner;
    if (M === 'hata') inner = errBlock('Kartlar'); else if (M === 'yukleniyor') inner = skRows(3, 72);
    else if (!cs.length && !ls.length) inner = `<div class="empty"><p>Kart eklemedin.</p><a class="btn" href="#/cuzdan">Kart ekle</a></div>`;
    else inner = `<div class="list">${cs.map((c) => `<a class="crow press rowhit" href="#/cuzdan?kart=${c.id}"><span class="swatch" style="background:${c.colour}"></span><span><span class="mname">${esc(c.name)} <span class="msub" style="display:inline">·· ${c.last4}</span></span></span><span class="figs">${roll('c-' + c.id, c.debt, `<b>${tl(c.debt)}</b>`)}<small>/ ${tl(c.limit)}</small></span>${meterHtml(c.debt / c.limit)}<span class="due">${dueLine(c)}</span></a>`).join('')}
      ${ls.map((l) => `<a class="crow press rowhit" href="#/cuzdan?sekme=krediler"><span class="swatch loan">${ic(IC.bank)}</span><span class="mname">${esc(l.name)}</span><span class="figs"><b>${tl(l.left * l.instalment)}</b><small>kalan</small></span>${meterHtml((l.left * l.instalment) / l.principal)}<span class="due"><span>${l.left} taksit · sıradaki ${dateLabel(l.next)} ${tl(l.instalment)}</span></span></a>`).join('')}</div>`;
    return `<section class="panel span-4 ozet-kart" aria-labelledby="h-kr"><header><h2 id="h-kr">Kartlar</h2><a class="link-btn card-link" href="#/cuzdan">Cüzdan</a></header>${inner}</section>`;
  }
  const AFTER = {};
  AFTER.ozet = () => {
    placeKpiRule();
    const wkEl = document.getElementById('week-chart');
    if (wkEl) { const wk = week(); Charts.bars(wkEl, { labels: wk.labels, values: wk.values, highlight: 6, height: 109, format: (v) => tl(v), xAt: [0, 3, 6] }); }
    const el = document.getElementById('ay-chart'); if (!el) return;
    const mo = S.ozetMonth, st = monthStats(mo), kind = S.kpi === 'gelen' ? 'gelir' : S.kpi === 'giden' ? 'gider' : 'net';
    const days = st.days || D.daysIn(mo.y, mo.m);
    const labels = Array.from({ length: days }, (_, i) => `${i + 1} ${AY_K[mo.m]}`);
    const series = [{ name: `${AYLAR[mo.m]}`, values: st.days ? D.cumulative(D.upTo(st.rows, days), days, kind) : Array(days).fill(0) }];
    if (st.tp) series.push({ name: `${AYLAR[st.pm.m]}`, values: D.cumulative(month(st.pm.y, st.pm.m), Math.min(days, D.daysIn(st.pm.y, st.pm.m)), kind), colour: getComputedStyle(el).getPropertyValue('--chart-3').trim() });
    // four x labels on one even step that ends on the last day (1, 10, 19, 28 Kas)
    const n = 3, xAt = Array.from({ length: n + 1 }, (_, k) => Math.round((k * (days - 1)) / n)).filter((v, k, a) => a.indexOf(v) === k);
    const flat = series.every((x) => x.values.every((v) => !v));
    const res = Charts.line(el, { labels, series, height: 180, format: (v) => (v < 0 ? MINUS : '') + tl(v), xAt, legend: '#ay-legend', yTicks: flat ? [0, 10000, 20000] : null });
    if (!reduced() && S._chartFade) { el.animate([{ opacity: 0.2 }, { opacity: 1 }], { duration: T, easing: EASE }); S._chartFade = false; }
    return res;
  };
  function placeKpiRule() {
    const rule = document.querySelector('.kpi-rule'), sel = document.querySelector('.kpi[aria-selected="true"]'); if (!rule || !sel) return;
    rule.style.width = sel.offsetWidth + 'px'; rule.style.transform = `translateX(${sel.offsetLeft}px)`;
  }

  /* ---------- Hareketler ---------- */
  function filtered(mo) {
    const q = S.filter.q.trim().toLocaleLowerCase('tr');
    return month(mo.y, mo.m).filter((r) => {
      if (S.filter.type === 'gider' && r.type !== 'gider') return false;
      if (S.filter.type === 'gelir' && r.type !== 'gelir') return false;
      if (S.filter.cats.length) { const okCat = S.filter.cats.some((c) => (c === 'gelir' ? r.type === 'gelir' : r.cat === c)); if (!okCat) return false; }
      if (q) { const hay = `${r.name} ${r.note} ${cat(r.cat).name} ${srcName(r.src)} ${r.amount} ${nf.format(r.amount)}`.toLocaleLowerCase('tr'); if (!hay.includes(q)) return false; }
      return true;
    });
  }
  const anyFilter = () => S.filter.type !== 'tumu' || S.filter.cats.length || S.filter.q;
  VIEWS.hareketler = () => {
    const mo = S.hMonth;
    const head = titleRow('Hareketler', `<span>${AYLAR[mo.m]} ${mo.y}</span>`);
    const catsInMonth = [...new Set(month(mo.y, mo.m).filter((r) => r.type === 'gider').map((r) => r.cat))];
    const chipIds = D.categories.filter((c) => c.type === 'gider' && (catsInMonth.includes(c.id) || S.filter.cats.includes(c.id))).map((c) => c.id).concat(['gelir']);
    const filters = `<div class="filters" role="group" aria-label="Süz">${monthSwitch('h', mo)}
      <label class="search">${ic(IC.search)}<span class="sr">Hareket ara</span><input id="q" type="search" placeholder="Hareket ara" value="${esc(S.filter.q)}" autocomplete="off"></label>
      ${segHtml('type', [['tumu', 'Tümü'], ['gider', 'Gider'], ['gelir', 'Gelir']], S.filter.type, 'Tür')}
      <div class="chips" id="chips">${chipIds.map((id) => `<button class="chip" type="button" data-act="chip" data-id="${id}" aria-pressed="${S.filter.cats.includes(id)}">${id === 'gelir' ? 'Gelir' : cat(id).name}${S.filter.cats.includes(id) ? ic(IC.x) : ''}</button>`).join('')}</div>
      <span id="clear-slot">${clearBtn()}</span></div>`;
    return head + `<div id="h-slide"><div id="h-strip"></div>${filters}<div class="grid top"><section class="panel span-8" aria-labelledby="h-list"><header><h2 id="h-list">${AYLAR[mo.m]} hareketleri</h2><span class="meta" id="h-count"></span></header><div id="h-rows"></div></section><section class="panel span-4" aria-labelledby="h-cat"><header><h2 id="h-cat">Nereye gitti</h2></header><div id="h-cats"></div></section></div></div>`;
  };
  const clearBtn = () => (anyFilter() ? '<button class="link-btn" type="button" data-act="clear">Filtreleri temizle</button>' : '');
  function segHtml(name, opts, val, label) {
    return `<div class="seg" role="radiogroup" aria-label="${label}" data-seg="${name}">${opts.map(([v, l]) => `<button type="button" role="radio" aria-checked="${v === val}" data-act="seg" data-seg="${name}" data-v="${v}" tabindex="${v === val ? 0 : -1}">${l}</button>`).join('')}<span class="seg-thumb" aria-hidden="true"></span></div>`;
  }
  function placeThumbs(root = document) {
    root.querySelectorAll('.seg').forEach((seg) => { const on = seg.querySelector('[aria-checked="true"]'), th = seg.querySelector('.seg-thumb'); if (!on || !th) return; th.style.width = on.offsetWidth - 6 + 'px'; th.style.transform = `translateX(${on.offsetLeft + 3}px)`; });
  }
  function hParts() {
    const mo = S.hMonth, rows = filtered(mo), M = S.mode, t = D.totals(rows);
    const strip = document.getElementById('h-strip'), list = document.getElementById('h-rows'), cats = document.getElementById('h-cats'), count = document.getElementById('h-count');
    if (!strip) return;
    strip.innerHTML = M === 'hata' ? '' : `<div class="strip">${[['Net', 'net', (t.net < 0 ? MINUS : '') + tl(t.net), 'lead', `<span class="cap-phone">${rows.length} hareket</span>`], ['Gelen', 'gelen', tl(t.gelen), ''], ['Giden', 'giden', tl(t.giden), ''], ['Hareket', 'count', String(rows.length), 'count']].map(([l, k, v, cls, cap]) => `<div class="cell ${cls}"><div class="kpi-label">${l}${anyFilter() ? ' (süzülmüş)' : ''}</div><div class="kpi-value">${M === 'yukleniyor' ? sk('110px', 24) : roll('hs-' + k, k === 'count' ? rows.length : t[k], v)}</div>${cap && M !== 'yukleniyor' ? `<div class="cap">${cap}</div>` : ''}</div>`).join('')}</div>`;
    count.textContent = M === 'normal' || M === 'bos' ? `${rows.length} hareket` : '';
    if (M === 'hata') { list.innerHTML = errBlock('Hareketler'); cats.innerHTML = errBlock('Kategoriler'); return; }
    if (M === 'yukleniyor') { list.innerHTML = skRows(6); cats.innerHTML = skRows(5, 44); return; }
    const all = month(mo.y, mo.m);
    if (!rows.length) list.innerHTML = all.length ? `<div class="empty"><p>Bu filtreyle hareket yok.</p><button class="btn" type="button" data-act="clear">Filtreleri temizle</button></div>` : `<div class="empty"><p>Bu ay henüz hareket yok. İlkini ekle.</p><button class="btn primary" type="button" data-act="quick">${ic(IC.plus)} Ekle</button></div>`;
    else {
      const days = [...new Set(rows.map((r) => r.d))].sort((a, b) => b - a);
      list.innerHTML = days.map((d) => { const dr = rows.filter((r) => r.d === d).slice().reverse(); const tot = dr.reduce((a, r) => a + (r.type === 'gelir' ? r.amount : r.type === 'gider' ? -r.amount : 0), 0);
        return `<div class="daygroup"><div class="dayhead"><span>${d} ${AYLAR[mo.m]} ${weekday({ y: mo.y, m: mo.m, d })}</span><span class="num">${sgn(tot)}</span></div>${dr.map(rowHtml).join('')}</div>`; }).join('');
    }
    const bc = D.byCategory(rows), max = bc.length ? bc[0].value : 1;
    cats.innerHTML = bc.length ? `<div class="barlist">${bc.map((c) => `<button class="barrow" type="button" data-act="chip" data-id="${c.cat}" aria-pressed="${S.filter.cats.includes(c.cat)}"><span class="fill" style="width:${(c.value / max) * 100}%"></span><span>${cat(c.cat).name}</span><span class="v">${tl(c.value)}</span></button>`).join('')}</div><div class="bartotal"><span>Toplam</span><b class="num">${tl(bc.reduce((a, c) => a + c.value, 0))}</b></div>`
      : `<div class="empty"><p>${all.length ? 'Bu filtrede gider yok.' : 'Bu ay gider yok.'}</p></div>`;
    const slot = document.getElementById('clear-slot'); if (slot && !!slot.firstElementChild !== !!anyFilter()) slot.innerHTML = clearBtn();
    document.querySelectorAll('#chips .chip').forEach((b) => { const on = S.filter.cats.includes(b.dataset.id); b.setAttribute('aria-pressed', on); b.innerHTML = (b.dataset.id === 'gelir' ? 'Gelir' : cat(b.dataset.id).name) + (on ? ic(IC.x) : ''); });
    attachSwipes();
  }
  function rowHtml(r) {
    const open = S.expanded === r.id, c = cat(r.cat);
    const extra = r.rec ? `Tekrarlayan: her ayın ${r.d}'i` : r.inst ? `Taksit ${r.inst.n}/${(S.installments.find((i) => i.id === r.inst.id) || { count: 6 }).count}` : r.type === 'odeme' ? 'Kart ödemesi' : '';
    const sub = [r.type === 'odeme' ? 'Transfer' : c.name, srcName(r.src), r.inst ? `Taksit ${r.inst.n}/6` : r.rec ? 'Tekrarlayan' : ''].filter(Boolean).join(' · ');
    return `<div class="rowwrap" data-row="${r.id}"><div class="swipe-under" aria-hidden="true"><span class="l">${ic(IC.pencil)} Düzenle</span><span class="r">Sil ${ic(IC.trash)}</span></div>
      <button class="mrow" type="button" data-act="expand" data-id="${r.id}" aria-expanded="${open}" aria-controls="d-${r.id}">${disc(r.type === 'odeme' ? IC.card : c.icon)}<span><span class="mname">${esc(r.name)}</span><span class="msub">${esc(sub)}</span></span><span class="mright">${amountOf(r)}<i class="ic chev" aria-hidden="true">&#xe06d;</i></span></button>
      <div class="expand ${open ? 'open' : ''}" id="d-${r.id}"><div>${open ? detailHtml(r, extra) : ''}</div></div></div>`;
  }
  function detailHtml(r, extra) {
    const ins = r.inst && S.installments.find((i) => i.id === r.inst.id);
    const info = esc(extra || r.note || '·') + (ins ? ` · kalan ${tl((ins.total / ins.count) * (ins.count - r.inst.n))}` : '');
    return `<div class="detail"><div class="kv"><span>Tarih</span><b>${weekday(r)}, ${dateLabel(r)}</b></div><div class="kv"><span>${r.type === 'gelir' ? 'Hesap' : 'Kart / hesap'}</span><b>${esc(srcFull(r.src))}</b></div>
      <div class="kv"><span>${extra ? 'Bilgi' : 'Not'}</span><b>${info}</b></div>
      <div class="acts"><button class="icon-btn" type="button" data-act="edit" data-id="${r.id}" aria-label="Düzenle" title="Düzenle">${ic(IC.pencil)}</button><button class="icon-btn" type="button" data-act="copy" data-id="${r.id}" aria-label="Kopyala" title="Kopyala">${ic(IC.copy)}</button><button class="icon-btn" type="button" data-act="delete" data-id="${r.id}" aria-label="Sil" title="Sil">${ic(IC.trash)}</button></div></div>`;
  }
  // opens one expandable region and closes the others; content exists only while open
  function toggleRegion(selector, isOn, fill) {
    document.querySelectorAll(selector).forEach((box) => {
      const on = isOn(box), inner = box.firstElementChild;
      if (on && !box.classList.contains('open')) { inner.innerHTML = fill(box); void box.offsetHeight; box.classList.add('open'); }
      else if (!on && box.classList.contains('open')) { box.classList.remove('open'); setTimeout(() => { if (!box.classList.contains('open')) inner.innerHTML = ''; }, reduced() ? 0 : T + 20); }
    });
  }
  AFTER.hareketler = () => { hParts(); placeThumbs(); };

  /* swipe on phone rows: track 1:1, past 96px commits */
  function attachSwipes() {
    if (S.layout !== 'phone') return;
    document.querySelectorAll('.rowwrap .mrow').forEach((btn) => {
      let x0 = null, dx = 0, moved = false;
      btn.addEventListener('pointerdown', (e) => { if (e.pointerType === 'mouse') return; x0 = e.clientX; dx = 0; moved = false; });
      btn.addEventListener('pointermove', (e) => { if (x0 == null) return; dx = e.clientX - x0; if (Math.abs(dx) > 8) { moved = true; btn.style.transform = `translateX(${dx}px)`; btn.style.transition = 'none'; } });
      const end = () => { if (x0 == null) return; const id = btn.dataset.id; x0 = null; btn.style.transition = `transform 200ms ${EASE}`; btn.style.transform = '';
        if (moved) { btn.dataset.swiped = '1'; setTimeout(() => delete btn.dataset.swiped, 50); if (dx < -96) deleteRow(id); else if (dx > 96) openSheet({ editId: id }, btn); } };
      btn.addEventListener('pointerup', end); btn.addEventListener('pointercancel', end);
    });
  }
  function setFilterAndRefresh() { hParts(); placeThumbs(); }

  /* ---------- Cüzdan ---------- */
  VIEWS.cuzdan = () => {
    if (S.params.kart) S.selectedCard = S.params.kart; if (S.params.sekme) S.walletTab = S.params.sekme;
    const cs = data.cards(), ls = data.loans(), M = S.mode;
    const debt = cs.reduce((a, c) => a + c.debt, 0), lim = cs.reduce((a, c) => a + c.limit, 0);
    const head = titleRow('Cüzdan', `<span>${cs.length} kart, ${ls.length} kredi</span>`);
    const bal = `<section class="panel span-6 balance" aria-labelledby="h-kb"><h2 id="h-kb" class="kpi-label" style="font-size:var(--fs-body);font-weight:400">Kart borcu</h2>${M === 'hata' ? errBlock('Kart borcu') : M === 'yukleniyor' ? `<div class="kpi-value">${sk('160px', 30)}</div>` : `<div class="kpi-value">${roll('w-debt', debt, tl(debt))}</div><div class="line num">Kalan limit ${tl(lim - debt)} / ${tl(lim)}</div>`}</section>`;
    const tiles = `<div class="span-6 tiles">${[['quick', IC.plus, 'Harcama ekle', ''], ['quick', IC.card, 'Ödeme gir', 'odeme'], ['addcard', IC.wallet, 'Kart ekle', ''], ['sort', IC.sort, S.sortMode ? 'Bitti' : 'Sırala', '']].map(([a, i, l, m]) => `<button class="tile" type="button" data-act="${a}" ${m ? `data-mode="${m}"` : ''} ${a === 'sort' ? `aria-pressed="${S.sortMode}"` : ''}>${ic(i)}<span>${l}</span></button>`).join('')}</div>`;
    const tabs = `<div class="utabs" role="tablist" aria-label="Cüzdan">${[['kartlar', 'Kartlar', cs.length], ['krediler', 'Krediler', ls.length]].map(([id, l, n]) => `<button type="button" role="tab" id="wt-${id}" aria-selected="${S.walletTab === id}" aria-controls="w-panel" data-act="wtab" data-id="${id}" tabindex="${S.walletTab === id ? 0 : -1}">${l}<span class="n">${n}</span></button>`).join('')}<span class="utab-ind" aria-hidden="true"></span></div>`;
    let panel;
    if (M === 'hata') panel = `<section class="panel">${errBlock(S.walletTab === 'kartlar' ? 'Kartlar' : 'Krediler')}</section>`;
    else if (M === 'yukleniyor') panel = `<div class="cards-strip">${sk('340px', 214)}${sk('340px', 214)}</div>`;
    else if (S.walletTab === 'kartlar') {
      if (!cs.length) panel = `<section class="panel"><div class="empty"><p>Kart eklemedin. Limitini ve son ödeme gününü takip etmek için ekle.</p><button class="btn primary" type="button" data-act="addcard">Kart ekle</button></div></section>`;
      else {
        const sel = cs.find((c) => c.id === S.selectedCard) || cs[0]; S.selectedCard = sel.id;
        const kas = data.rows().filter((r) => r.src === sel.id && r.y === TODAY.y && r.m === TODAY.m).slice().reverse().slice(0, 4);
        const after = data.rows().filter((r) => r.src === sel.id && r.type === 'gider' && r.y === sel.statement.y && r.m === sel.statement.m && r.d > sel.statement.d).reduce((a, r) => a + r.amount, 0);
        panel = `<div class="strip-wrap"><div class="strip-nav"><button class="icon-btn" type="button" data-act="strip" data-dir="-1" aria-label="Önceki kart">${ic(IC.left)}</button><button class="icon-btn" type="button" data-act="strip" data-dir="1" aria-label="Sonraki kart">${ic(IC.right)}</button></div>
          <div class="cards-strip" id="w-panel" role="listbox" aria-orientation="horizontal" aria-label="Kartlar${S.sortMode ? ', sıralama: kartı sürükle ya da Alt ve ok tuşları' : ''}" aria-labelledby="wt-kartlar">${cs.map((c) => cardFace(c, c.id === sel.id)).join('')}</div></div>
          <div class="grid top" style="margin-top:var(--gap)"><section class="panel span-6" aria-labelledby="h-sh"><header><h2 id="h-sh">Son hareketler<span class="meta">${esc(sel.short)}</span></h2></header>${kas.length ? `<div class="list">${kas.map((r) => `<a class="mrow press" href="#/hareketler?ac=${r.id}">${disc(cat(r.cat).icon)}<span><span class="mname">${esc(r.name)}</span><span class="msub">${cat(r.cat).name} · ${dateLabel(r)}</span></span>${amountOf(r)}</a>`).join('')}</div>` : `<div class="empty"><p>Bu ay bu kartla harcama yok.</p></div>`}</section>
          <section class="panel span-6" aria-labelledby="h-eo"><header><h2 id="h-eo">Ekstre ve ödeme</h2><button class="btn" type="button" data-act="quick" data-mode="odeme" data-card="${sel.id}">Ödeme gir</button></header><dl class="kvlist"><div><dt>Ekstre kesimi</dt><dd>${dateLabel(sel.statement)}</dd></div><div><dt>Son ödeme</dt><dd>${dateLabel(sel.due)}</dd></div><div><dt>Ekstreden sonra</dt><dd>${D.dayDiff(sel.statement, TODAY) >= 0 ? tl(after) : '·'}</dd></div><div><dt>Borç</dt><dd>${roll('sel-debt', sel.debt, tl(sel.debt))}</dd></div><div><dt>Kalan limit</dt><dd>${tl(sel.limit - sel.debt)} / ${tl(sel.limit)}</dd></div></dl></section></div>`;
      }
    } else {
      panel = ls.length ? `<section class="panel" id="w-panel" role="tabpanel" aria-labelledby="wt-krediler"><div class="list">${ls.map((l) => `<div class="crow"><span class="swatch loan">${ic(IC.bank)}</span><span><span class="mname">${esc(l.name)}</span><span class="msub">${l.left} taksit kaldı · sıradaki ${dateLabel(l.next)} ${tl(l.instalment)}</span></span><span class="figs"><b>${tl(l.left * l.instalment)}</b><small>/ ${tl(l.principal)}</small></span>${meterHtml((l.left * l.instalment) / l.principal)}</div>`).join('')}</div><div class="panel-foot"><a class="link-btn card-link" href="#/tekrarlayanlar">Taksit kuralını gör</a></div></section>`
        : `<section class="panel" id="w-panel" role="tabpanel"><div class="empty"><p>Kredi eklemedin.</p></div></section>`;
    }
    return head + `<div class="grid top">${bal}${tiles}</div>${tabs}${panel}`;
  };
  function cardFace(c, sel) {
    return `<button class="cface" type="button" role="option" aria-selected="${sel}" data-act="card" data-id="${c.id}" style="--card:${c.colour}" aria-label="${esc(c.name)} ·· ${c.last4}, borç ${tl(c.debt)}, kalan limit ${tl(c.limit - c.debt)}">
      <span class="top"><span>${esc(c.name)}</span>${c.isDefault ? '<span class="pill">Varsayılan</span>' : ''}</span><span class="digits">·· ${c.last4}</span>
      <span class="figrow"><span><span class="lbl">Borç</span><span class="debt">${roll('cf-' + c.id, c.debt, tl(c.debt))}</span></span><span class="right"><span class="lbl">Kalan limit</span><span class="lim">${tl(c.limit - c.debt)}</span></span></span>${meterHtml(c.debt / c.limit)}
      <span class="foot">${dueLine(c)}</span>${S.sortMode ? `<span class="grip">${ic(IC.grip)}</span>` : ''}</button>`;
  }
  AFTER.cuzdan = () => {
    placeUtab();
    const strip = document.querySelector('.cards-strip'); if (!strip) return;
    const sel = strip.querySelector('[aria-selected="true"]');
    if (S._keepScroll != null) { strip.scrollLeft = S._keepScroll; S._keepScroll = null; } else if (sel) strip.scrollLeft = Math.max(0, sel.offsetLeft - 2);
    if (S.sortMode) attachReorder(strip);
  };
  function placeUtab() { const ind = document.querySelector('.utab-ind'), on = document.querySelector('.utabs [aria-selected="true"]'); if (ind && on) { ind.style.width = on.offsetWidth + 'px'; ind.style.transform = `translateX(${on.offsetLeft}px)`; } }
  function flip(container, mutate) {
    const els = [...container.children], first = new Map(els.map((e) => [e.dataset.id, e.getBoundingClientRect().left]));
    mutate();
    if (reduced()) return;
    [...container.children].forEach((e) => { const f = first.get(e.dataset.id); if (f == null) return; const dx = f - e.getBoundingClientRect().left; if (dx) e.animate([{ transform: `translateX(${dx}px)` }, { transform: 'none' }], { duration: T, easing: EASE }); });
  }
  function moveCard(id, dir) {
    const i = S.cards.findIndex((c) => c.id === id), j = i + dir; if (j < 0 || j >= S.cards.length) return;
    const strip = document.querySelector('.cards-strip');
    [S.cards[i], S.cards[j]] = [S.cards[j], S.cards[i]];
    flip(strip, () => { const a = strip.children[i], b = strip.children[j]; if (dir > 0) strip.insertBefore(b, a); else strip.insertBefore(a, b); });
    const el = strip.querySelector(`[data-id="${id}"]`); el && el.focus();
    say(`${S.cards[j].name} ${j + 1}. sırada`);
  }
  function attachReorder(strip) {
    strip.querySelectorAll('.cface').forEach((el) => {
      let startX = null, dragging = false;
      el.addEventListener('pointerdown', (e) => { startX = e.clientX; dragging = false; el.setPointerCapture(e.pointerId); });
      el.addEventListener('pointermove', (e) => {
        if (startX == null) return; const dx = e.clientX - startX;
        if (!dragging && Math.abs(dx) > 10) { dragging = true; el.classList.add('dragging'); }
        if (!dragging) return; el.style.transform = `translateX(${dx}px) scale(1.04)`;
        const w = el.offsetWidth + 14; if (Math.abs(dx) > w / 2) { const dir = dx > 0 ? 1 : -1; startX += dir * w; el.style.transform = ''; moveCard(el.dataset.id, dir); }
      });
      const up = () => { if (startX == null) return; startX = null; el.classList.remove('dragging'); el.style.transform = ''; if (dragging) { el.dataset.dragged = '1'; setTimeout(() => delete el.dataset.dragged, 50); } };
      el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up);
    });
  }

  /* ---------- Bütçe ---------- */
  VIEWS.butce = () => {
    const rows = budgetRows(S.ozetMonth), M = S.mode, B = data.budgets();
    const spent = rows.reduce((a, b) => a + b.spent, 0), lim = rows.reduce((a, b) => a + b.limit, 0), over = rows.filter((b) => b.spent > b.limit).length;
    const head = titleRow('Bütçe', M === 'normal' && rows.length ? `<span class="num">${tl(spent)} / ${tl(lim)} · ${rows.length} bütçe${over ? `, ${over} aşıldı` : ''}</span>` : `<span>${AYLAR[S.ozetMonth.m]} ${S.ozetMonth.y}</span>`, monthSwitch('ozet', S.ozetMonth));
    const mrows = month(S.ozetMonth.y, S.ozetMonth.m);
    const nob = D.categories.filter((c) => c.type === 'gider' && !B[c.id] && c.id !== 'diger').map((c) => ({ c, v: mrows.filter((r) => r.cat === c.id && r.type === 'gider').reduce((a, r) => a + r.amount, 0) }));
    let list;
    if (M === 'hata') list = errBlock('Bütçeler'); else if (M === 'yukleniyor') list = skRows(4, 72);
    else if (!rows.length) list = `<div class="empty"><p>Henüz bütçe yok. Bir kategoriye sınır koy.</p></div>`;
    else list = `<div class="list">${rows.map((b) => `<div class="plan-row">${disc(b.icon)}<a class="bname go-link" href="#/hareketler?kategori=${b.id}&ay=${S.ozetMonth.y}-${S.ozetMonth.m}" style="display:flex;align-items:center;gap:8px;min-height:var(--hit)"><span class="mname">${b.name}</span>${budgetPill(b)}</a>
        <span class="figs">${S.editingLimit === b.id ? `<input class="field-in" id="lim-in" inputmode="numeric" aria-label="${b.name} bütçe sınırı" value="${b.limit}">` : `<span>${roll('bl-' + b.id, b.spent, `<b>${tl(b.spent)}</b>`)} / <button class="limit-btn" type="button" data-act="limit" data-id="${b.id}" aria-label="${b.name} sınırı ${tl(b.limit)}, değiştir">${tl(b.limit)}</button></span>`}${S.savedStamp === b.id ? '<small class="stamp-ok">Kaydedildi</small>' : ''}</span>
        ${meterHtml(b.ratio)}<span class="ends"><span>${tl(0)}</span><span>${b.spent > b.limit ? `Bütçe ${tl(b.spent - b.limit)} aştı` : `${tl(b.limit - b.spent)} kaldı`}</span><span>${tl(b.limit)}</span></span></div>`).join('')}</div>`;
    const side = `<section class="panel span-4" aria-labelledby="h-bs"><header><h2 id="h-bs">Bütçesiz kategoriler</h2></header>${M === 'yukleniyor' ? skRows(4, 44) : M === 'hata' ? errBlock('Kategoriler') : `<div class="list">${nob.map(({ c, v }) => `<div class="mrow" style="grid-template-columns:36px minmax(0,1fr) auto">${disc(c.icon)}<span><span class="mname">${c.name}</span><span class="msub num">Bu ay ${tl(v)}</span></span>${S.editingLimit === 'new-' + c.id ? `<input class="field-in" id="lim-in" inputmode="numeric" aria-label="${c.name} için bütçe" placeholder="₺0">` : `<button class="btn" type="button" data-act="limit" data-id="new-${c.id}">Bütçe koy</button>`}</div>`).join('')}</div>`}</section>`;
    return head + `<div class="grid top"><section class="panel span-8" aria-labelledby="h-bl"><header><h2 id="h-bl">${AYLAR[S.ozetMonth.m]} bütçeleri</h2></header>${list}</section>${side}</div>`;
  };
  AFTER.butce = () => { const i = document.getElementById('lim-in'); if (i) { i.focus(); i.select(); } };

  /* ---------- Tekrarlayanlar ---------- */
  VIEWS.tekrarlayanlar = () => {
    const rs = data.recurring(), ins = data.installments(), M = S.mode;
    const gel = rs.filter((r) => r.type === 'gelir' && !r.paused).reduce((a, r) => a + r.amount, 0), gid = rs.filter((r) => r.type === 'gider' && !r.paused).reduce((a, r) => a + r.amount, 0);
    const head = titleRow('Tekrarlayanlar', M === 'normal' && rs.length ? `<span class="num">Her ay ${sgn(gel)} gelen, ${sgn(-gid)} giden</span>` : '', `<button class="btn" type="button" data-act="addrule">${ic(IC.plus)} Tekrarlayan ekle</button>`);
    const nm = nextM(TODAY);
    const upcoming = rs.filter((r) => !r.paused).map((r) => ({ d: r.day, name: r.name, v: r.override ?? r.amount, type: r.type })).concat(ins.filter((i) => i.paid < i.count).map((i) => ({ d: i.day, name: `${i.name} ${i.paid + 1}/${i.count}`, v: i.total / i.count, type: 'gider' }))).sort((a, b) => a.d - b.d);
    let list;
    if (M === 'hata') list = errBlock('Kurallar'); else if (M === 'yukleniyor') list = skRows(5, 72);
    else if (!rs.length && !ins.length) list = `<div class="empty"><p>Maaş, kira, abonelik gibi her ay tekrarlananları bir kez tanımla.</p><button class="btn primary" type="button" data-act="addrule">Tekrarlayan ekle</button></div>`;
    else list = `<div class="list">${rs.map((r) => { const open = S.ruleOpen === r.id; const loan = r.loan ? S.loans.find((l) => l.id === r.loan) : null;
      return `<div class="${r.paused ? 'paused' : ''}"><button class="rrow-head" type="button" data-act="rule" data-id="${r.id}" aria-expanded="${open}" aria-controls="rb-${r.id}">${disc(cat(r.cat).icon)}<span><span class="mname">${esc(r.name)}</span><span class="msub">Her ayın ${r.day}'${r.day === 1 ? 'i' : r.day === 5 ? 'i' : r.day === 6 ? 'sı' : 'i'} · ${srcName(r.src)}${loan ? ` · ${loan.left} taksit kaldı` : ''}${r.paused ? ' · Duraklatıldı' : ''}${r.override != null ? ` · ${AYLAR[nm.m]}: ${tl(r.override)}` : ''}</span></span><span class="pill">${r.freq}</span><span class="mright">${r.type === 'gelir' ? `<span class="amt in">${sgn(r.amount)}</span>` : `<span class="amt">${sgn(-r.amount)}</span>`}<i class="ic chev" aria-hidden="true">&#xe06d;</i></span></button>
        <div class="expand ${open ? 'open' : ''}" id="rb-${r.id}"><div>${open ? ruleBody(r) : ''}</div></div></div>`; }).join('')}
      ${ins.map((i) => `<div class="rrow-head" style="cursor:default">${disc(cat(i.cat).icon)}<span><span class="mname">${esc(i.name)} <span class="msub" style="display:inline">${tl(i.total)}</span></span><span class="msub">Taksit ${i.paid}/${i.count} · aylık ${tl(i.total / i.count)} · kalan ${tl((i.count - i.paid) * (i.total / i.count))} · sıradaki ${i.day} ${AYLAR[nm.m]}</span><span class="segs" aria-hidden="true">${Array.from({ length: i.count }, (_, k) => `<i class="${k < i.paid ? 'on' : ''}"></i>`).join('')}</span></span><span class="pill">${i.paid}/${i.count}</span><span class="amt">${sgn(-(i.total / i.count))}</span></div>`).join('')}</div>`;
    const side = `<section class="panel span-4" aria-labelledby="h-up"><header><h2 id="h-up">${AYLAR[nm.m]}'ta sırada</h2></header>${M === 'yukleniyor' ? skRows(6, 44) : M === 'hata' ? errBlock('Takvim') : upcoming.length ? `<div class="list">${upcoming.map((u) => `<div class="mrow" style="grid-template-columns:52px minmax(0,1fr) auto;min-height:var(--hit)"><span class="notice num">${u.d} ${AY_K[nm.m]}</span><span class="mname">${esc(u.name)}</span><span class="amt ${u.type === 'gelir' ? 'in' : ''}">${sgn(u.type === 'gelir' ? u.v : -u.v)}</span></div>`).join('')}</div>` : `<div class="empty"><p>${AYLAR[nm.m]} için sırada bir şey yok.</p></div>`}</section>`;
    return head + `<div class="grid top"><section class="panel span-8" aria-labelledby="h-rl"><header><h2 id="h-rl">Kurallar ve taksitler</h2></header>${list}</section>${side}</div>`;
  };
  function ruleBody(r) {
    const nm = nextM(TODAY);
    return `<div class="rbody"><label>${AYLAR[nm.m]} tutarı<input class="field-in" data-act="override" data-id="${r.id}" inputmode="numeric" value="${r.override ?? r.amount}"></label><div><span class="notice">Sıklık</span>${segHtml('freq-' + r.id, [['Haftalık', 'Haftalık'], ['Aylık', 'Aylık'], ['Yıllık', 'Yıllık']], r.freq, 'Sıklık')}</div><button class="btn" type="button" data-act="pause" data-id="${r.id}">${r.paused ? 'Devam ettir' : 'Duraklat'}</button>${S.savedStamp === r.id ? '<span class="stamp-ok" role="status">Kaydedildi</span>' : '<span></span>'}</div>`;
  }
  AFTER.tekrarlayanlar = () => placeThumbs();

  /* ---------- Ayarlar ---------- */
  VIEWS.ayarlar = () => {
    const g = D.categories.filter((c) => c.type === 'gider').length, i = D.categories.filter((c) => c.type === 'gelir').length;
    const counts = `${data.rows().length} hareket, ${data.cards().length} kart, ${data.loans().length} kredi ve ${data.recurring().length} tekrarlayan`;
    const sec = (title, desc, panel) => `<section class="set-sec" aria-label="${title}"><div class="set-label"><h2>${title}</h2><p>${desc}</p></div><div class="set-panel">${panel}</div></section>`;
    return titleRow('Ayarlar', '') +
      sec('Görünüm', `Şu an: ${{ koyu: 'Koyu', acik: 'Açık', sistem: 'Sistem' }[S.theme]}.`, `<div class="set-row"><span class="t">Tema</span><span class="d">Sistem, telefonun ayarını izler.</span>${segHtml('theme', [['koyu', 'Koyu'], ['acik', 'Açık'], ['sistem', 'Sistem']], S.theme, 'Tema')}</div>`) +
      sec('Bildirim', 'Günde en fazla bir hatırlatma.', `<div class="set-row"><span class="t">Akşam hatırlatması ${S.reminder ? '<span class="pill pos">Açık</span>' : '<span class="pill">Kapalı</span>'}</span><span class="d">Gün içinde hiçbir şey girmediysen 21:00'de hatırlatır.</span><button class="toggle" type="button" role="switch" aria-checked="${S.reminder}" aria-label="Akşam hatırlatması" data-act="reminder"></button></div>${S.reminder ? `<div class="preview"><img src="${logoSrc()}" alt="" width="22" height="22"><div><b>Melfi · 21:00</b><span>Bugün bir şey girmedin.</span></div></div>` : ''}${S.savedStamp === 'reminder' ? '<span class="stamp-ok">Kaydedildi</span>' : ''}`) +
      sec('Kategoriler', `Gider ${g}, gelir ${i}.`, `<div class="set-row"><span class="t">Kategoriler</span><span class="d">Ad, simge ve sıra.</span><button class="btn" type="button" data-act="soon" data-what="Kategori düzenleme">Kategorileri düzenle</button></div>`) +
      sec('Veri', `Son yedek ${dateLabel(D.lastBackup)} ${D.lastBackup.time}.`, `<div class="btn-row"><button class="btn" type="button" data-act="export" data-kind="yedek" data-label="Yedek indir">${ic(IC.download)} Yedek indir</button><button class="btn" type="button" data-act="export" data-kind="csv" data-label="CSV indir">${ic(IC.sheet)} CSV indir (${AYLAR[TODAY.m]} ${TODAY.y})</button><button class="btn" type="button" data-act="export" data-kind="md" data-label="Ay özetini kopyala">${ic(IC.clip)} Ay özetini kopyala</button></div><span class="inline-err" id="exp-err" role="status"></span>`) +
      sec('Tüm verileri sil', 'Bu işlem geri alınamaz.', `<div class="set-row"><span class="t">Tüm verileri sil</span><span class="d">${counts} silinir.</span><button class="btn danger" type="button" data-act="wipe">Tüm verileri sil</button></div>`);
  };
  AFTER.ayarlar = () => placeThumbs();

  /* ---------- overlays ---------- */
  let overlay = null, returnFocus = null;
  function closeOverlays(restore = true) {
    if (!overlay) return; const o = overlay; overlay = null;
    const done = () => o.nodes.forEach((n) => n.remove());
    if (!reduced() && o.panel) { const a = o.panel.animate(o.bottom ? [{ transform: o.panel.style.transform || 'translateY(0)' }, { transform: 'translateY(100%)' }] : [{ opacity: 1 }, { opacity: 0 }], { duration: o.bottom ? 260 : 140, easing: EASE }); o.scrim && o.scrim.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200 }); after(a, o.bottom ? 260 : 140, done); } else done();
    document.removeEventListener('keydown', trap, true);
    const mt = document.querySelector('[data-act="menu"]'); if (mt) mt.setAttribute('aria-expanded', 'false');
    if (restore && returnFocus && document.contains(returnFocus)) returnFocus.focus(); returnFocus = null;
  }
  function trap(e) {
    if (!overlay) return;
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); closeOverlays(); return; }
    if (e.key !== 'Tab') return;
    const f = [...overlay.panel.querySelectorAll('button:not([disabled]):not([tabindex="-1"]), input, a[href], [tabindex="0"]')].filter((x) => x.offsetParent !== null);
    if (!f.length) return; const first = f[0], last = f.at(-1);
    if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); } else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
  }
  function openOverlay({ html, cls = 'sheet', label, bottom = false, trigger, onclick, scrim = true }) {
    closeOverlays(false);
    returnFocus = trigger || document.activeElement;
    const sc = scrim ? Object.assign(document.createElement('div'), { className: 'scrim' }) : null;
    const p = document.createElement('section'); p.className = cls + (bottom ? ' bottom' : ''); p.setAttribute('role', 'dialog'); p.setAttribute('aria-modal', 'true'); p.setAttribute('aria-label', label); p.innerHTML = html;
    if (sc) { document.body.append(sc); sc.addEventListener('click', () => closeOverlays()); }
    document.body.append(p);
    overlay = { panel: p, scrim: sc, nodes: [sc, p].filter(Boolean), bottom };
    if (onclick) p.addEventListener('click', onclick);
    document.addEventListener('keydown', trap, true);
    if (!reduced()) { p.animate(bottom ? [{ transform: 'translateY(100%)' }, { transform: 'translateY(0)' }] : [{ opacity: 0 }, { opacity: 1 }], { duration: bottom ? 380 : 160, easing: EASE }); sc && sc.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 220 }); }
    else if (bottom) p.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 100 });
    if (bottom) attachDrag(p);
    return p;
  }
  function attachDrag(p) {
    const grab = p.querySelector('.grab'); if (!grab) return;
    let y0 = null, t0 = 0, dy = 0;
    grab.addEventListener('pointerdown', (e) => { y0 = e.clientY; t0 = performance.now(); dy = 0; grab.setPointerCapture(e.pointerId); p.style.transition = 'none'; });
    grab.addEventListener('pointermove', (e) => { if (y0 == null) return; dy = Math.max(0, e.clientY - y0); p.style.transform = `translateY(${dy}px)`; });
    const up = () => { if (y0 == null) return; const v = dy / Math.max(1, performance.now() - t0); y0 = null;
      if (dy > p.offsetHeight * 0.3 || v > 0.5) closeOverlays(); else { p.style.transition = `transform 380ms ${EASE}`; p.style.transform = 'translateY(0)'; } };
    grab.addEventListener('pointerup', up); grab.addEventListener('pointercancel', up);
  }

  /* ----- quick entry sheet ----- */
  let Q = null;
  function openSheet(opts = {}, trigger) {
    const edit = opts.editId ? S.rows.find((r) => r.id === opts.editId) : null, copy = opts.copyId ? S.rows.find((r) => r.id === opts.copyId) : null, base = edit || copy;
    Q = { mode: opts.mode || (base ? (base.type === 'gelir' ? 'gelir' : base.type === 'odeme' ? 'odeme' : 'gider') : 'gider'), amount: base ? String(base.amount).replace('.', ',') : '', cat: base ? base.cat : null,
      src: opts.card || (base ? base.src : (S.cards.find((c) => c.isDefault) || { id: 'vadesiz' }).id), date: edit ? { y: edit.y, m: edit.m, d: edit.d } : { ...TODAY },
      note: base ? base.note : '', editId: edit ? edit.id : null, picker: null, done: null, error: null };
    if (Q.mode === 'odeme' && !S.cards.some((c) => c.id === Q.src)) Q.src = S.cards[0] && S.cards[0].id;
    if (Q.mode === 'odeme' && !base) { const c = S.cards.find((x) => x.id === Q.src); if (c && c.debt > 0) Q.amount = nf.format(c.debt).replace(/\./g, ''); }
    const bottom = S.layout !== 'wide';
    const p = openOverlay({ html: '', label: Q.mode === 'odeme' ? 'Kart ödemesi' : edit ? 'Hareketi düzenle' : 'Yeni hareket', bottom, trigger, onclick: sheetClick });
    p.id = 'quick'; drawSheet();
    const f = p.querySelector('[role="radio"][aria-checked="true"]') || p.querySelector('button'); f && f.focus();
  }
  const qAmount = () => parseFloat((Q.amount || '0').replace(',', '.')) || 0;
  function drawSheet(focusSel) {
    const p = document.getElementById('quick'); if (!p) return;
    const bottom = S.layout !== 'wide', cats = D.categories.filter((c) => c.type === (Q.mode === 'gelir' ? 'gelir' : 'gider'));
    const amt = qAmount();
    const srcOpts = Q.mode === 'odeme' ? S.cards.map((c) => [c.id, `${c.name} ·· ${c.last4}`]) : [...S.cards.map((c) => [c.id, `${c.name} ·· ${c.last4}`]), ...D.accounts.map((a) => [a.id, a.name])];
    const dates = Array.from({ length: 7 }, (_, k) => { const dt = new Date(TODAY.y, TODAY.m, TODAY.d - k); return { y: dt.getFullYear(), m: dt.getMonth(), d: dt.getDate(), l: k === 0 ? 'Bugün' : k === 1 ? 'Dün' : `${weekday({ y: dt.getFullYear(), m: dt.getMonth(), d: dt.getDate() })}` }; });
    const dLab = (o) => { const k = D.dayDiff(o, TODAY); return `${k === 0 ? 'Bugün' : k === 1 ? 'Dün' : weekday(o)}, ${o.d} ${AY_K[o.m]}`; };
    const valid = amt > 0 && (Q.mode === 'odeme' ? !!Q.src : !!Q.cat);
    const title = Q.mode === 'odeme' ? 'Kart ödemesi' : Q.editId ? 'Hareketi düzenle' : 'Yeni hareket';
    p.innerHTML = `${bottom ? '<div class="grab" aria-hidden="true"><span></span></div>' : ''}<div class="sheet-head"><h2>${title}</h2><button class="icon-btn" type="button" data-q="close" aria-label="Kapat">${ic(IC.x)}</button></div>
      ${Q.mode === 'odeme' ? '' : `<div style="display:flex;justify-content:center;margin-top:6px">${segHtml('qmode', [['gider', 'Gider'], ['gelir', 'Gelir']], Q.mode, 'Tür')}</div>`}
      <output class="amount ${amt ? '' : 'zero'}" aria-live="polite" aria-label="Tutar">${amountDisplay()}</output>
      ${Q.mode === 'odeme' ? '' : `<div class="catgrid" role="radiogroup" aria-label="Kategori">${cats.map((c) => `<button class="catbtn" type="button" role="radio" aria-checked="${Q.cat === c.id}" data-q="cat" data-id="${c.id}">${disc(c.icon)}<span>${c.name}</span></button>`).join('')}</div>`}
      <div class="pick">
        <button class="pickrow" type="button" data-q="pick" data-p="src" aria-expanded="${Q.picker === 'src'}"><span class="k">${Q.mode === 'odeme' ? 'Ödenen kart' : Q.mode === 'gelir' ? 'Hesap' : 'Kart / hesap'}</span><span class="v">${(S.cards.find((c) => c.id === Q.src) ? `<span class="swatch" style="width:20px;height:13px;background:${S.cards.find((c) => c.id === Q.src).colour}"></span>` : '')}${esc(srcFull(Q.src))}${ic(IC.down)}</span></button>
        ${Q.picker === 'src' ? `<div class="options" role="listbox" aria-label="Kart / hesap">${srcOpts.map(([id, l]) => `<button class="opt ${Q.src === id ? 'on' : ''}" type="button" role="option" aria-selected="${Q.src === id}" data-q="src" data-id="${id}">${esc(l)}${Q.src === id ? ic(IC.check) : ''}</button>`).join('')}</div>` : ''}
        ${Q.mode === 'odeme' ? `<div class="pickrow"><span class="k">Kaynak</span><span class="v">Vadesiz hesap</span></div>` : ''}
        <button class="pickrow" type="button" data-q="pick" data-p="date" aria-expanded="${Q.picker === 'date'}"><span class="k">Tarih</span><span class="v">${dLab(Q.date)}${ic(IC.down)}</span></button>
        ${Q.picker === 'date' ? `<div class="options" role="listbox" aria-label="Tarih">${dates.map((o) => `<button class="opt ${D.dayDiff(o, Q.date) === 0 ? 'on' : ''}" type="button" role="option" aria-selected="${D.dayDiff(o, Q.date) === 0}" data-q="date" data-v="${o.y}-${o.m}-${o.d}">${o.l}, ${o.d} ${AY_K[o.m]}${D.dayDiff(o, Q.date) === 0 ? ic(IC.check) : ''}</button>`).join('')}</div>` : ''}
        ${Q.mode === 'odeme' ? '' : `<label class="pickrow"><span class="k">Not</span><input id="q-note" type="text" placeholder="Not ekle" value="${esc(Q.note)}" autocomplete="off"></label>`}
      </div>
      ${bottom ? `<div class="keypad" aria-label="Tuş takımı">${['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', 'del'].map((k) => `<button class="key" type="button" data-q="key" data-k="${k}" aria-label="${k === 'del' ? 'Sil' : k === ',' ? 'Virgül' : k}">${k === 'del' ? ic(IC.del) : k}</button>`).join('')}</div>` : ''}
      <div class="save-row">${Q.error ? `<span class="inline-err" role="alert">${Q.error}</span>` : ''}${Q.done ? `<div class="confirm" role="status">${ic(IC.check)}${Q.done.text}</div>${Q.done.note ? `<p class="confirm-note">${Q.done.note}</p>` : ''}` : `<button class="btn accent" type="button" data-q="save" ${valid ? '' : 'disabled'}>${Q.mode === 'odeme' ? 'Ödemeyi kaydet' : 'Kaydet'}${bottom ? '' : ' <kbd>⌘⏎</kbd>'}</button>`}</div>`;
    placeThumbs(p);
    const note = p.querySelector('#q-note'); if (note) note.addEventListener('input', () => { Q.note = note.value; });
    if (focusSel) { const f = p.querySelector(focusSel); f && f.focus(); }
  }
  function amountDisplay() { if (!Q.amount) return '₺0'; const [i, d] = Q.amount.split(','); return '₺' + nf.format(+i || 0) + (d != null ? ',' + d : ''); }
  function qKey(k) {
    if (Q.done) return;
    if (k === 'del') Q.amount = Q.amount.slice(0, -1);
    else if (k === ',') { if (!Q.amount.includes(',')) Q.amount = (Q.amount || '0') + ','; }
    else { const [i, d] = Q.amount.split(','); if (d != null && d.length >= 2) return; if (d == null && (i || '').length >= 7) return; Q.amount = Q.amount === '0' ? k : Q.amount + k; }
    const out = document.querySelector('#quick .amount'); if (!out) return;
    out.textContent = amountDisplay(); out.classList.toggle('zero', !qAmount());
    const save = document.querySelector('#quick [data-q="save"]'); if (save) save.disabled = !(qAmount() > 0 && (Q.mode === 'odeme' ? !!Q.src : !!Q.cat));
    if (!reduced() && k !== 'del') out.animate([{ transform: 'scale(1.04)' }, { transform: 'scale(1)' }], { duration: 120, easing: 'ease-out' });
  }
  function sheetClick(e) {
    const b = e.target.closest('[data-q], [data-act="seg"]'); if (!b) return;
    if (b.dataset.act === 'seg' && b.dataset.seg === 'qmode') { Q.mode = b.dataset.v; Q.cat = null; Q.picker = null; drawSheet(`[data-seg="qmode"][data-v="${Q.mode}"]`); return; }
    const q = b.dataset.q;
    if (q === 'close') closeOverlays();
    else if (q === 'cat') { Q.cat = b.dataset.id; drawSheet(`[data-q="cat"][data-id="${Q.cat}"]`); }
    else if (q === 'pick') { Q.picker = Q.picker === b.dataset.p ? null : b.dataset.p; drawSheet(`[data-q="pick"][data-p="${b.dataset.p}"]`); }
    else if (q === 'src') { Q.src = b.dataset.id; Q.picker = null; drawSheet('[data-p="src"]'); }
    else if (q === 'date') { const [y, m, d] = b.dataset.v.split('-').map(Number); Q.date = { y, m, d }; Q.picker = null; drawSheet('[data-p="date"]'); }
    else if (q === 'key') qKey(b.dataset.k);
    else if (q === 'save') saveSheet();
  }
  function saveSheet() {
    const amt = qAmount(); if (!(amt > 0)) return;
    if (S.mode === 'hata') { Q.error = 'Kaydedilemedi. Tekrar dene.'; drawSheet('[data-q="save"]'); return; }
    let text, note = '';
    if (Q.mode === 'odeme') {
      const c = S.cards.find((x) => x.id === Q.src); const paid = Math.min(amt, c.debt + amt);
      c.debt = Math.max(0, Math.round((c.debt - paid) * 100) / 100);
      S.rows.push({ id: 'h' + (++seq), ...Q.date, name: `${c.short} ödemesi`, cat: 'diger', type: 'odeme', amount: amt, src: c.id, note: 'Vadesiz hesaptan' });
      text = `${tl(amt)} ödendi · ${c.short}`;
    } else {
      const type = Q.mode === 'gelir' ? 'gelir' : 'gider';
      if (Q.editId) { const r = S.rows.find((x) => x.id === Q.editId); adjustCard(r, -1); Object.assign(r, { ...Q.date, type, cat: Q.cat, amount: amt, src: Q.src, note: Q.note, name: r.cat === Q.cat ? r.name : cat(Q.cat).name }); adjustCard(r, 1); text = `Güncellendi · ${cat(Q.cat).name}`; }
      else { const r = { id: 'h' + (++seq), ...Q.date, name: Q.note || cat(Q.cat).name, cat: Q.cat, type, amount: amt, src: Q.src, note: Q.note && Q.note !== cat(Q.cat).name ? '' : '' }; if (Q.note) r.name = Q.note; S.rows.push(r); adjustCard(r, 1); S._newRow = r.id; text = `${type === 'gelir' ? sgn(amt) : sgn(-amt)} kaydedildi · ${cat(Q.cat).name}`; }
      if (type === 'gider' && S.budgets[Q.cat]) { const b = budgetRows({ y: Q.date.y, m: Q.date.m }).find((x) => x.id === Q.cat); if (b && b.spent > b.limit) note = `${b.name} bütçesi ${tl(b.spent - b.limit)} aştı`; else if (b && b.ratio >= 0.85) note = `${b.name} bütçesinin %${Math.round(b.ratio * 100)}'i doldu`; }
    }
    if (navigator.vibrate) navigator.vibrate(12);
    Q.done = { text, note }; drawSheet();
    animateRoll = true; render(); syncNav(); highlightNew();
    setTimeout(() => { if (overlay && document.getElementById('quick')) closeOverlays(); }, note ? 1600 : 900);
  }
  function adjustCard(r, dir) { const c = S.cards.find((x) => x.id === r.src); if (c && r.type === 'gider') c.debt = Math.round((c.debt + dir * r.amount) * 100) / 100; }
  function highlightNew() {
    const id = S._newRow; S._newRow = null; if (!id || reduced()) return;
    document.querySelectorAll(`[data-row="${id}"]`).forEach((el) => { const h = el.offsetHeight; el.animate([{ height: '0px', opacity: 0 }, { height: h + 'px', opacity: 1 }], { duration: 200, easing: EASE }); });
  }

  /* ----- delete with undo ----- */
  let undoTimer = null;
  function deleteRow(id) {
    const i = S.rows.findIndex((r) => r.id === id); if (i < 0) return; const r = S.rows[i];
    const el = document.querySelector(`.rowwrap[data-row="${id}"]`);
    const commit = () => { if (!S.rows.includes(r)) return; S.rows.splice(S.rows.indexOf(r), 1); adjustCard(r, -1); if (S.expanded === id) S.expanded = null; animateRoll = true; if (S.route === 'hareketler') { rollPrev = {}; document.querySelectorAll('[data-roll]').forEach((x) => { rollPrev[x.dataset.roll] = +x.dataset.v; }); hParts(); runRolls(); } else render(); };
    if (el && !reduced()) { const a = el.animate([{ height: el.offsetHeight + 'px', opacity: 1 }, { height: '0px', opacity: 0 }], { duration: 200, easing: EASE, fill: 'forwards' }); after(a, 200, commit); } else commit();
    toast(`Silindi · ${r.name}`, 'Geri al', () => { if (S.rows.includes(r)) return; S.rows.splice(Math.min(i, S.rows.length), 0, r); adjustCard(r, 1); S._newRow = r.id; animateRoll = true; render(); syncNav(); highlightNew(); });
  }
  function toast(text, action, fn) {
    document.querySelectorAll('.toast').forEach((t) => t.remove()); clearTimeout(undoTimer);
    const t = document.createElement('div'); t.className = 'toast'; t.setAttribute('role', 'status');
    t.innerHTML = `<span>${esc(text)}</span>${action ? `<button class="btn" type="button">${ic(IC.retry)} ${action}</button>` : ''}`;
    document.body.append(t);
    if (!reduced()) t.animate([{ transform: 'translate(-50%, 16px)', opacity: 0 }, { transform: 'translate(-50%, 0)', opacity: 1 }], { duration: 320, easing: 'cubic-bezier(0.23, 1, 0.32, 1)' });
    if (action) t.querySelector('button').addEventListener('click', () => { t.remove(); clearTimeout(undoTimer); fn(); });
    undoTimer = setTimeout(() => t.remove(), 4500);
  }
  const live = Object.assign(document.createElement('div'), { className: 'sr' }); live.setAttribute('aria-live', 'polite'); document.body.append(live);
  const say = (m) => { live.textContent = m; };

  /* ----- ⌘K palette ----- */
  function openPalette(trigger) {
    const p = openOverlay({ cls: 'sheet palette', label: 'Ara', trigger, html: `<label class="search">${ic(IC.search)}<span class="sr">Hareket ara</span><input id="pq" type="search" placeholder="Hareket ara ya da hızlı giriş" autocomplete="off" role="combobox" aria-expanded="true" aria-controls="pres"></label><div id="pres" role="listbox" aria-label="Sonuçlar"></div>` });
    let active = 0;
    const draw = () => {
      const q = p.querySelector('#pq').value.trim().toLocaleLowerCase('tr');
      const res = q ? data.rows().filter((r) => `${r.name} ${cat(r.cat).name} ${r.amount}`.toLocaleLowerCase('tr').includes(q)).slice(-6).reverse() : data.rows().filter((r) => r.y === TODAY.y && r.m === TODAY.m).slice(-4).reverse();
      const items = [{ kind: 'quick' }, ...res.map((r) => ({ kind: 'row', r }))]; active = Math.min(active, items.length - 1);
      p.querySelector('#pres').innerHTML = `<h3>Hızlı giriş</h3><button class="opt ${active === 0 ? 'on' : ''}" type="button" role="option" aria-selected="${active === 0}" data-i="0">${ic(IC.plus)} Yeni hareket ekle</button><h3>${q ? 'Hareketler' : 'Son hareketler'}</h3>${res.length ? res.map((r, k) => `<button class="opt ${active === k + 1 ? 'on' : ''}" type="button" role="option" aria-selected="${active === k + 1}" data-i="${k + 1}"><span>${esc(r.name)}</span><span class="notice">${dateLabel(r)} · ${r.type === 'gelir' ? sgn(r.amount) : sgn(-r.amount)}</span></button>`).join('') : '<p class="notice" style="padding:8px 10px">Bu aramayla hareket yok.</p>'}`;
      p._items = items;
    };
    const go = (i) => { const it = p._items[i]; if (!it) return; if (it.kind === 'quick') { closeOverlays(false); openSheet({}, returnFocus); } else { closeOverlays(false); S.expanded = it.r.id; S.hMonth = { y: it.r.y, m: it.r.m }; S.filter = { type: 'tumu', cats: [], q: '' }; location.hash = `#/hareketler?ac=${it.r.id}`; if (S.route === 'hareketler') onRoute(false); } };
    const inp = p.querySelector('#pq'); inp.addEventListener('input', () => { active = 0; draw(); });
    inp.addEventListener('keydown', (e) => { if (e.key === 'ArrowDown') { e.preventDefault(); active = Math.min(active + 1, p._items.length - 1); draw(); } else if (e.key === 'ArrowUp') { e.preventDefault(); active = Math.max(0, active - 1); draw(); } else if (e.key === 'Enter') { e.preventDefault(); go(active); } });
    p.addEventListener('click', (e) => { const b = e.target.closest('[data-i]'); if (b) go(+b.dataset.i); });
    draw(); inp.focus();
  }

  /* ----- month picker ----- */
  function openMonthPicker(btn) {
    const which = btn.dataset.which, mo = which === 'h' ? S.hMonth : S.ozetMonth; let year = mo.y;
    const r = btn.getBoundingClientRect();
    const p = openOverlay({ cls: 'pop', label: 'Ay seç', trigger: btn, scrim: false, html: '' });
    p.style.left = Math.max(8, Math.min(r.left + scrollX, innerWidth - 300)) + 'px'; p.style.top = r.bottom + scrollY + 4 + 'px';
    const draw = () => { p.innerHTML = `${segHtml('year', [['2024', '2024'], ['2025', '2025'], ['2026', '2026']], String(year), 'Yıl')}<div class="mgrid">${AY_K.map((m, i) => `<button type="button" data-m="${i}" ${year === mo.y && i === mo.m ? 'aria-current="true"' : ''} ${year > TODAY.y || (year === TODAY.y && i > TODAY.m + 1) ? 'disabled' : ''}>${m}</button>`).join('')}</div>`; placeThumbs(p); };
    p.addEventListener('click', (e) => { const y = e.target.closest('[data-seg="year"]'); if (y) { year = +y.dataset.v; draw(); p.querySelector(`[data-v="${year}"]`).focus(); return; } const m = e.target.closest('[data-m]'); if (m && !m.disabled) { closeOverlays(); setMonth(which, { y: year, m: +m.dataset.m }); } });
    draw(); p.querySelector('[aria-current="true"]') ? p.querySelector('[aria-current="true"]').focus() : p.querySelector('button').focus();
    setTimeout(() => document.addEventListener('pointerdown', function out(e) { if (!p.contains(e.target)) { document.removeEventListener('pointerdown', out); if (overlay && overlay.panel === p) closeOverlays(false); } }), 0);
  }
  function setMonth(which, mo) {
    const cur = which === 'h' ? S.hMonth : S.ozetMonth, dir = (mo.y * 12 + mo.m) - (cur.y * 12 + cur.m); if (!dir) return;
    if (which === 'h') { S.hMonth = mo; S.expanded = null; } else S.ozetMonth = mo;
    const focusSel = document.activeElement && document.activeElement.dataset && document.activeElement.dataset.dir ? `[data-act="month"][data-dir="${document.activeElement.dataset.dir}"]` : null;
    render();
    const tgt = which === 'h' ? document.getElementById('h-slide') : document.querySelector('.grid');
    if (tgt && !reduced()) tgt.animate([{ transform: `translateX(${dir > 0 ? 24 : -24}px)`, opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: T, easing: EASE });
    if (focusSel) { const f = document.querySelector(focusSel); f && f.focus(); }
    say(`${AYLAR[mo.m]} ${mo.y}`);
  }

  /* ----- exports ----- */
  function exportData(btn) {
    const kind = btn.dataset.kind, label = btn.dataset.label, err = document.getElementById('exp-err'); err.textContent = '';
    const rows = month(TODAY.y, TODAY.m);
    const fail = (m) => { err.textContent = m; };
    try {
      if (S.mode === 'hata') throw new Error('x');
      if (kind === 'md') {
        const t = D.totals(rows); const md = `# Melfi · ${AYLAR[TODAY.m]} ${TODAY.y}\n\n- Gelen: ${tl(t.gelen)}\n- Giden: ${tl(t.giden)}\n- Net: ${sgn(t.net)}\n\n## Kategoriler\n${D.byCategory(rows).map((c) => `- ${cat(c.cat).name}: ${tl(c.value)}`).join('\n')}\n`;
        (navigator.clipboard ? navigator.clipboard.writeText(md) : Promise.reject()).then(() => done('Kopyalandı', 'Ay özeti panoya kopyalandı'), () => fail('Kopyalanamadı. Tekrar dene.'));
        return;
      }
      const blob = kind === 'csv' ? new Blob(['﻿tarih;ad;kategori;tür;tutar;kart/hesap\n' + rows.map((r) => [`${r.y}-${String(r.m + 1).padStart(2, '0')}-${String(r.d).padStart(2, '0')}`, r.name, cat(r.cat).name, r.type, r.amount, srcName(r.src)].join(';')).join('\n')], { type: 'text/csv' })
        : new Blob([JSON.stringify({ schema: 1, rows: S.rows, cards: S.cards, recurring: S.recurring }, null, 2)], { type: 'application/json' });
      const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: kind === 'csv' ? 'melfi-2026-11.csv' : 'melfi-yedek-2026-11-28.json' });
      a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1000);
      done('İndirildi', kind === 'csv' ? 'CSV indirildi' : 'Yedek indirildi');
    } catch { fail('İndirilemedi. Tekrar dene.'); }
    function done(word, msg) {
      btn.innerHTML = `${ic(IC.check)} ${word}`; toast(msg);
      setTimeout(() => { if (document.contains(btn)) btn.innerHTML = `${ic(kind === 'md' ? IC.clip : kind === 'csv' ? IC.sheet : IC.download)} ${label}${kind === 'csv' ? ` (${AYLAR[TODAY.m]} ${TODAY.y})` : ''}`; }, 2000);
    }
  }

  /* ---------- theme ---------- */
  function applyTheme(animate) {
    const t = S.theme === 'sistem' ? (matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark') : S.theme === 'acik' ? 'light' : 'dark';
    const root = document.documentElement;
    if (animate && !reduced()) { root.classList.add('theming'); setTimeout(() => root.classList.remove('theming'), 260); }
    if (t === 'light') root.setAttribute('data-theme', 'light'); else root.removeAttribute('data-theme');
    document.querySelectorAll('.brand img, .preview img').forEach((i) => { i.src = logoSrc(); });
  }

  /* ---------- events ---------- */
  document.addEventListener('click', (e) => {
    const a = e.target.closest('[data-act]'); if (!a || a.closest('#quick')) return;
    const act = a.dataset.act;
    if (act === 'quick') { e.preventDefault(); openSheet({ mode: a.dataset.mode, card: a.dataset.card }, a); }
    else if (act === 'palette') openPalette(a);
    else if (act === 'menu') { a.setAttribute('aria-expanded', 'true'); openOverlay({ cls: 'sheet', label: 'Menü', trigger: a, html: `<div class="sheet-head">${brand()}<button class="icon-btn" type="button" data-close aria-label="Kapat">${ic(IC.x)}</button></div><nav class="nav" style="margin-top:8px">${ROUTES.map(navLink).join('')}</nav>`, onclick: (ev) => { if (ev.target.closest('[data-close]') || ev.target.closest('a')) closeOverlays(false); } }); }
    else if (act === 'kpi') { S.kpi = a.dataset.k; S._chartFade = true; document.querySelectorAll('.kpi').forEach((k) => { const on = k.dataset.k === S.kpi; k.setAttribute('aria-selected', on); k.tabIndex = on ? 0 : -1; }); placeKpiRule(); const head = document.querySelector('.chart-head h3'); head.textContent = `${KPIS.find((x) => x.id === S.kpi).label}, gün gün birikimli`; const link = document.querySelector('#h-ay ~ .card-link, .panel header .card-link'); if (link) link.setAttribute('href', `#/hareketler?tur=${S.kpi === 'gelen' ? 'gelir' : S.kpi === 'giden' ? 'gider' : 'tumu'}&ay=${S.ozetMonth.y}-${S.ozetMonth.m}`); document.getElementById('ay-chart').setAttribute('aria-labelledby', 'kt-' + S.kpi); AFTER.ozet(); }
    else if (act === 'month') setMonth(a.dataset.which, (+a.dataset.dir > 0 ? nextM : prevM)(a.dataset.which === 'h' ? S.hMonth : S.ozetMonth));
    else if (act === 'month-pick') openMonthPicker(a);
    else if (act === 'seg') onSeg(a);
    else if (act === 'chip') { const id = a.dataset.id; S.filter.cats = S.filter.cats.includes(id) ? S.filter.cats.filter((x) => x !== id) : [...S.filter.cats, id]; fadeList(); }
    else if (act === 'clear') { S.filter = { type: 'tumu', cats: [], q: '' }; const q = document.getElementById('q'); if (q) q.value = ''; document.querySelectorAll('[data-seg="type"][role="radio"]').forEach((b) => { b.setAttribute('aria-checked', b.dataset.v === 'tumu'); b.tabIndex = b.dataset.v === 'tumu' ? 0 : -1; }); fadeList(); const q2 = document.getElementById('q'); q2 && q2.focus(); }
    else if (act === 'expand') { if (a.dataset.swiped) return; const id = a.dataset.id; S.expanded = S.expanded === id ? null : id;
      document.querySelectorAll('.rowwrap .mrow').forEach((b) => b.setAttribute('aria-expanded', b.dataset.id === S.expanded));
      toggleRegion('.rowwrap .expand', (box) => box.id === 'd-' + S.expanded, (box) => { const r = S.rows.find((x) => 'd-' + x.id === box.id); const extra = r.rec ? `Tekrarlayan: her ayın ${r.d}'i` : r.inst ? `Taksit ${r.inst.n}/${(S.installments.find((i) => i.id === r.inst.id) || { count: 6 }).count}` : r.type === 'odeme' ? 'Kart ödemesi' : ''; return detailHtml(r, extra); }); }
    else if (act === 'edit') openSheet({ editId: a.dataset.id }, a);
    else if (act === 'copy') openSheet({ copyId: a.dataset.id }, a);
    else if (act === 'delete') deleteRow(a.dataset.id);
    else if (act === 'retry') { S.mode = 'normal'; history.replaceState(null, '', location.pathname + location.hash); render(); }
    else if (act === 'card') { if (a.dataset.dragged) return; if (S.sortMode) return; const strip = a.parentElement; S._keepScroll = strip.scrollLeft; S.selectedCard = a.dataset.id; history.replaceState(null, '', '#/cuzdan'); S.params = {}; render(); const f = document.querySelector(`.cface[data-id="${S.selectedCard}"]`); f && f.focus({ preventScroll: true }); }
    else if (act === 'strip') { const s = document.querySelector('.cards-strip'); s.scrollBy({ left: +a.dataset.dir * 354, behavior: reduced() ? 'auto' : 'smooth' }); }
    else if (act === 'wtab') { S.walletTab = a.dataset.id; S.params = {}; history.replaceState(null, '', '#/cuzdan'); render(); document.querySelector(`#wt-${S.walletTab}`).focus(); }
    else if (act === 'sort') { S.sortMode = !S.sortMode; S.walletTab = 'kartlar'; render(); say(S.sortMode ? 'Sıralama açık. Kartı sürükle ya da Alt ve ok tuşlarını kullan.' : 'Sıralama kapandı.'); const t = document.querySelector('[data-act="sort"]'); t && t.focus(); }
    else if (act === 'addcard') toast('Kart ekleme bu prototipte gösterilmiyor');
    else if (act === 'addrule') toast('Tekrarlayan ekleme bu prototipte gösterilmiyor');
    else if (act === 'soon') toast(`${a.dataset.what} bu prototipte gösterilmiyor`);
    else if (act === 'limit') { S.editingLimit = a.dataset.id; render(); }
    else if (act === 'rule') { const id = a.dataset.id; S.ruleOpen = S.ruleOpen === id ? null : id;
      document.querySelectorAll('.rrow-head[data-act="rule"]').forEach((h) => h.setAttribute('aria-expanded', h.dataset.id === S.ruleOpen));
      toggleRegion('[id^="rb-"]', (box) => box.id === 'rb-' + S.ruleOpen, (box) => ruleBody(S.recurring.find((r) => 'rb-' + r.id === box.id))); placeThumbs(); }
    else if (act === 'pause') { const r = S.recurring.find((x) => x.id === a.dataset.id); r.paused = !r.paused; render(); toast(r.paused ? `${r.name} duraklatıldı` : `${r.name} devam ediyor`); }
    else if (act === 'reminder') { S.reminder = !S.reminder; S.savedStamp = 'reminder'; render(); document.querySelector('[data-act="reminder"]').focus(); setTimeout(() => { S.savedStamp = null; const s = document.querySelector('.set-panel .stamp-ok'); s && s.remove(); }, 2000); }
    else if (act === 'export') exportData(a);
    else if (act === 'wipe') confirmWipe(a);
    else if (act === 'devmode') { S.mode = a.dataset.v; render(); devPanel(); }
  });
  function fadeList() { const l = document.getElementById('h-rows'); setFilterAndRefresh(); if (l && !reduced()) l.animate([{ opacity: 0.4 }, { opacity: 1 }], { duration: 180, easing: EASE }); }
  function onSeg(b) {
    const name = b.dataset.seg, v = b.dataset.v, seg = b.closest('.seg');
    seg.querySelectorAll('[role="radio"]').forEach((x) => { x.setAttribute('aria-checked', x === b); x.tabIndex = x === b ? 0 : -1; }); placeThumbs(seg.parentElement || document);
    if (name === 'type') { S.filter.type = v; fadeList(); }
    else if (name === 'theme') { S.theme = v; localStorage.setItem('melfi-tema', v); applyTheme(true); const lbl = seg.closest('.set-sec').querySelector('.set-label p'); lbl.textContent = `Şu an: ${{ koyu: 'Koyu', acik: 'Açık', sistem: 'Sistem' }[v]}.`; }
    else if (name.startsWith('freq-')) { const r = S.recurring.find((x) => x.id === name.slice(5)); r.freq = v; S.savedStamp = r.id; render(); setTimeout(() => { S.savedStamp = null; }, 2000); const f = document.querySelector(`[data-seg="${name}"][data-v="${v}"]`); f && f.focus(); }
  }
  function confirmWipe(trigger) {
    const counts = `${S.rows.length} hareket, ${S.cards.length} kart, ${S.loans.length} kredi ve ${S.recurring.length} tekrarlayan`;
    const p = openOverlay({ label: 'Tüm verileri sil', trigger, html: `<div class="sheet-head" style="margin-top:8px"><h2>Tüm veriler silinsin mi?</h2><button class="icon-btn" type="button" data-w="no" aria-label="Kapat">${ic(IC.x)}</button></div><p style="color:var(--muted);margin:8px 0 16px">${counts} silinecek. Bu işlem geri alınamaz.</p><div class="btn-row"><button class="btn" type="button" data-w="no">Vazgeç</button><button class="btn danger" type="button" data-w="yes">${ic(IC.trash)} Hepsini sil</button></div>`,
      onclick: (e) => { const b = e.target.closest('[data-w]'); if (!b) return; if (b.dataset.w === 'no') { closeOverlays(); return; } const snap = { rows: S.rows, cards: S.cards, loans: S.loans, recurring: S.recurring, installments: S.installments, budgets: S.budgets };
        S.rows = []; S.cards = []; S.loans = []; S.recurring = []; S.installments = []; S.budgets = {}; closeOverlays(false); render(); toast('Tüm veriler silindi', 'Geri al', () => { Object.assign(S, snap); render(); }); } });
    p.querySelector('[data-w="no"]').focus();
  }
  document.addEventListener('keydown', (e) => {
    const t = e.target, typing = t.matches && t.matches('input, textarea');
    if (overlay && document.getElementById('quick') && Q) {
      if ((e.metaKey || e.ctrlKey) && e.key === 'Enter') { e.preventDefault(); saveSheet(); return; }
      if (typing) return;
      if (/^[0-9]$/.test(e.key)) { e.preventDefault(); qKey(e.key); return; }
      if (e.key === ',' || e.key === '.') { e.preventDefault(); qKey(','); return; }
      if (e.key === 'Backspace') { e.preventDefault(); qKey('del'); return; }
      if (e.key === 'Enter' && !t.closest('button')) { e.preventDefault(); saveSheet(); return; }
      return;
    }
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); overlay ? closeOverlays() : openPalette(document.activeElement); return; }
    if (overlay) return;
    if (!typing && ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'n' || (!e.metaKey && !e.ctrlKey && !e.altKey && e.key.toLowerCase() === 'n'))) { e.preventDefault(); openSheet({}, document.activeElement); return; }
    if (typing && t.id === 'lim-in') {
      if (e.key === 'Escape') { S.editingLimit = null; render(); return; }
      if (e.key === 'Enter') { const v = parseInt(t.value.replace(/\D/g, ''), 10); const id = S.editingLimit.replace('new-', ''); if (v > 0) { S.budgets[id] = v; S.savedStamp = id; } S.editingLimit = null; animateRoll = true; render(); setTimeout(() => { S.savedStamp = null; const s = document.querySelector('.stamp-ok'); s && s.remove(); }, 2000); return; }
    }
    if (typing && t.dataset.act === 'override') {
      if (e.key === 'Enter') { const r = S.recurring.find((x) => x.id === t.dataset.id); const v = parseInt(t.value.replace(/\D/g, ''), 10); r.override = v > 0 && v !== r.amount ? v : null; S.savedStamp = r.id; render(); setTimeout(() => { S.savedStamp = null; }, 2000); const f = document.querySelector(`[data-act="override"][data-id="${r.id}"]`); f && f.focus(); }
      if (e.key === 'Escape') { S.ruleOpen = null; render(); const h = document.querySelector(`[data-act="rule"][data-id="${t.dataset.id}"]`); h && h.focus(); }
      return;
    }
    if (!typing && S.route === 'hareketler' && (e.key === '[' || e.key === ']')) { setMonth('h', (e.key === ']' ? nextM : prevM)(S.hMonth)); return; }
    if (!typing && S.route === 'ozet' && (e.key === '[' || e.key === ']')) { setMonth('ozet', (e.key === ']' ? nextM : prevM)(S.ozetMonth)); return; }
    // roving focus in tablists, radiogroups and the card strip
    const group = t.closest && t.closest('[role="tablist"], [role="radiogroup"], [role="listbox"].cards-strip');
    if (group && ['ArrowLeft', 'ArrowRight'].includes(e.key)) {
      const items = [...group.querySelectorAll('[role="tab"], [role="radio"], [role="option"]')], i = items.indexOf(t); if (i < 0) return;
      e.preventDefault();
      if (e.altKey && S.sortMode && group.classList.contains('cards-strip')) { moveCard(t.dataset.id, e.key === 'ArrowRight' ? 1 : -1); return; }
      const n = items[(i + (e.key === 'ArrowRight' ? 1 : -1) + items.length) % items.length]; n.focus(); n.click(); return;
    }
    // list keyboard: up/down move, E edits, Delete removes
    const row = t.closest && t.closest('.rowwrap');
    if (row && t.classList.contains('mrow')) {
      const rows = [...document.querySelectorAll('.rowwrap .mrow')], i = rows.indexOf(t);
      if (e.key === 'ArrowDown' && rows[i + 1]) { e.preventDefault(); rows[i + 1].focus(); }
      else if (e.key === 'ArrowUp' && rows[i - 1]) { e.preventDefault(); rows[i - 1].focus(); }
      else if (e.key.toLowerCase() === 'e') { e.preventDefault(); openSheet({ editId: t.dataset.id }, t); }
      else if (e.key === 'Delete' || e.key === 'Backspace') { e.preventDefault(); const next = rows[i + 1] || rows[i - 1]; deleteRow(t.dataset.id); setTimeout(() => { const f = next && document.querySelector(`[data-row="${next.dataset.id}"] .mrow`); f && f.focus(); }, 230); }
    }
  });
  let qTimer = null;
  document.addEventListener('input', (e) => { if (e.target.id === 'q') { clearTimeout(qTimer); qTimer = setTimeout(() => { S.filter.q = e.target.value; setFilterAndRefresh(); }, 150); } });

  function devPanel() {
    document.querySelectorAll('.dev').forEach((d) => d.remove());
    const d = document.createElement('div'); d.className = 'dev'; d.setAttribute('role', 'group'); d.setAttribute('aria-label', 'Prototip durumu');
    d.innerHTML = `<span>Durum</span>${[['normal', 'Normal'], ['bos', 'Boş'], ['yukleniyor', 'Yükleniyor'], ['hata', 'Hata']].map(([v, l]) => `<button class="chip" type="button" data-act="devmode" data-v="${v}" aria-pressed="${S.mode === v}">${l}</button>`).join('')}`;
    document.body.append(d);
  }

  /* ---------- start ---------- */
  applyTheme(false);
  matchMedia('(prefers-color-scheme: light)').addEventListener('change', () => { if (S.theme === 'sistem') applyTheme(true); });
  renderShell();
  onRoute(true);
  document.fonts.ready.then(() => { placeKpiRule(); placeThumbs(); placeUtab(); syncNav();
    window.__melfiFonts = ['400', '500', '600'].map((w) => ({ w, ok: document.fonts.check(`${w} 14px Geist`) })); });
})();
/* ?selftest loads the in-browser checks in selftest.js */
if (location.search.includes('selftest')) document.head.append(Object.assign(document.createElement('script'), { src: 'selftest.js' }));
