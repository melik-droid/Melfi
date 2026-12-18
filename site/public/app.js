import { Component } from './vendor/preact.module.js';
import { TEXT } from './text.js';
import { view } from './view.js';
import { SPRING, LIGHT, DARK, BASE, TODAY, BUDGETS, CASH, PAYEES, fmt, money, SECTION_ORDER, bal, SAMPLES, parseQuick, taksitPlan, releaseDate, releaseItems, SAVINGS } from './logic.js';

const initialLang = () => {
  try { const saved = localStorage.getItem('melfi-site-lang'); if (saved === 'tr' || saved === 'en') return saved; } catch (e) { /* storage may be blocked */ }
  return (navigator.language || 'tr').toLowerCase().startsWith('tr') ? 'tr' : 'en';
};

const initialDark = () => typeof document !== 'undefined' && document.documentElement.getAttribute('data-theme') === 'dark';

const CAT_ICON = { Market: 'shopping-cart', Yemek: 'utensils', Ulaşım: 'car', Fatura: 'receipt', Giyim: 'shirt', Sağlık: 'heart-pulse', Elektronik: 'tv', Eğlence: 'ticket', Abonelik: 'repeat', Kira: 'house', Diğer: 'ellipsis' };

export class Page extends Component {
  state = { lang: initialLang(), ready: false, introOn: false, introDone: false, sr: false, seen: {}, markOn: false, artW: 0, menu: false, dark: initialDark(), hidden: false, mode: 'daily', entries: [], front: 0,
    qa: false, qaText: '', pal: false, palText: '', palSel: 0, toast: null,
    strip: { on: false, day: 0 }, tk: { buy: 24, cut: 20, n: 3 },
    paid: 1, confirmed: false, logOpen: false, releases: [],
    wOnay: false, navPill: false, vw: typeof window === 'undefined' ? 1280 : window.innerWidth, vh: typeof window === 'undefined' ? 800 : window.innerHeight,
    ph: { on: false, sheet: false, kind: 'Gider', amt: '', cat: 'Market', pay: 'Nakit', exp: 0, inc: 0, acct: 0, cats: {}, confirmed: false } };
  timers = [];
  later(fn, ms) { const id = setTimeout(fn, ms); this.timers.push(id); return id; }
  render() { return view(this.renderVals()); }
  setLang = (lang) => {
    try { localStorage.setItem('melfi-site-lang', lang); } catch (e) { /* storage may be blocked */ }
    this.applyLang(lang);
    this.setState({ lang });
  };
  // The document's language, title and description follow the page's language.
  applyLang(lang) {
    const t = TEXT[lang];
    document.documentElement.lang = lang;
    document.title = t.metaTitle;
    const meta = document.querySelector('meta[name=description]');
    if (meta) meta.setAttribute('content', t.metaDesc);
  }
  artRef = (el) => { this.artEl = el; };
  // The header's menu on a phone: closes on a tap elsewhere, on Escape and on scrolling.
  toggleMenu = () => this.setState((s) => ({ menu: !s.menu }));
  closeMenu = () => { if (this.state.menu) this.setState({ menu: false }); };
  onDocDown = (e) => {
    if (!this.state.menu) return;
    const t = e.target;
    if (t && t.closest && (t.closest('#site-menu') || t.closest('[data-menu-btn]'))) return;
    this.setState({ menu: false });
  };
  onDocKey = (e) => {
    if (e.key !== 'Escape' || !this.state.menu) return;
    this.setState({ menu: false });
    const btn = document.querySelector('[data-menu-btn]');
    if (btn) btn.focus();
  };
  // The theme is the whole page's: the window, the phone and the page around them switch together.
  setTheme = (dark, remember = true) => {
    if (remember) { try { localStorage.setItem('melfi-site-theme', dark ? 'dark' : 'light'); } catch (e) { /* storage may be blocked */ } }
    document.documentElement.setAttribute('data-theme', dark ? 'dark' : 'light');
    const meta = document.querySelector('meta[name=theme-color]');
    if (meta) meta.setAttribute('content', dark ? '#0E0F12' : '#FCFCFD');
    this.setState({ dark });
  };
  onSystemTheme = (e) => {
    let saved = null;
    try { saved = localStorage.getItem('melfi-site-theme'); } catch (err) { /* storage may be blocked */ }
    if (saved !== 'dark' && saved !== 'light') this.setTheme(e.matches, false);
  };
  flash(text) {
    const id = Date.now() + Math.random();
    this.setState({ toast: { id, text, undo: false } });
    this.later(() => this.setState((t) => (t.toast && t.toast.id === id ? { toast: null } : null)), 4000);
  }
  componentDidMount() {
    this.applyLang(this.state.lang);
    // Built from the changelog at deploy; without it the list stays empty.
    import('./releases.js')
      .then((m) => this.setState({ releases: m.RELEASES || [] }))
      .catch(() => {});
    if (window.ResizeObserver && this.artEl) {
      this.ro = new ResizeObserver((list) => {
        const w = Math.round(list[0].contentRect.width);
        if (w && w !== this.state.artW) this.setState({ artW: w });
      });
      this.ro.observe(this.artEl);
    }
    this.mq = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : null;
    if (this.mq && this.mq.addEventListener) this.mq.addEventListener('change', this.onSystemTheme);
    this.rm = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    document.addEventListener('scroll', this.onScroll, true);
    document.addEventListener('pointerdown', this.onDocDown);
    document.addEventListener('keydown', this.onDocKey);
    window.addEventListener('resize', this.onScroll);
    if (this.rm) { this.setState({ introOn: true, introDone: true, markOn: true, ph: { ...this.state.ph, on: true } }); return; }
    this.setState({ ready: true });
    requestAnimationFrame(() => requestAnimationFrame(() => this.setState({ introOn: true })));
    this.later(() => this.setState({ introDone: true }), 3000);
    this.later(() => this.setState({ markOn: true }), 1000);
    const els = Array.from(document.querySelectorAll('[data-reveal]'));
    if (els.length && 'IntersectionObserver' in window) {
      this.io = new IntersectionObserver((list) => {
        list.forEach((en) => {
          if (!en.isIntersecting) return;
          const id = en.target.getAttribute('data-reveal');
          const dd = +en.target.getAttribute('data-day');
          if (dd && !this.scrolled) { this.maxSeen = Math.max(this.maxSeen || 0, dd); this.setStrip(this.maxSeen); }
          this.setState((s) => ({ seen: { ...s.seen, [id]: true } }));
          if (id === 'phone') this.later(() => this.setState((s) => ({ ph: { ...s.ph, on: true } })), 150);
          this.io.unobserve(en.target);
        });
      }, { threshold: 0.12 });
      els.forEach((el) => this.io.observe(el));
      this.setState({ sr: true });
    }
    // One demonstration after the entrance, unless the visitor starts interacting.
    this.auto = true;
    const mini = document.querySelector('[data-mini]');
    if (mini && 'IntersectionObserver' in window) {
      this.demoIo = new IntersectionObserver((list) => {
        if (!list[0].isIntersecting) return;
        this.demoIo.disconnect();
        this.later(() => { if (this.auto) this.demo(SAMPLES[this.state.lang][2], true); }, 600);
      }, { threshold: 0.6 });
      this.demoIo.observe(mini);
    } else this.later(() => { if (this.auto) this.demo(SAMPLES[this.state.lang][2], true); }, 3800);
  }
  componentWillUnmount() {
    this.timers.forEach(clearTimeout); if (this.io) this.io.disconnect(); if (this.ro) this.ro.disconnect(); if (this.demoIo) this.demoIo.disconnect();
    if (this.mq && this.mq.removeEventListener) this.mq.removeEventListener('change', this.onSystemTheme);
    document.removeEventListener('pointerdown', this.onDocDown); document.removeEventListener('keydown', this.onDocKey);
    document.removeEventListener('scroll', this.onScroll, true); window.removeEventListener('resize', this.onScroll);
  }
  // ----- the month strip: the page is the month, the strip follows the entry the reader is on
  setStrip(day) {
    const on = day > 0;
    this.setState((s) => (s.strip.on === on && s.strip.day === day ? null : { strip: { on, day } }));
  }
  onScroll = () => {
    this.scrolled = true;
    if (this.state.menu) this.setState({ menu: false });
    const pill = window.scrollY > 24;
    if (pill !== this.state.navPill) this.setState({ navPill: pill });
    if (window.innerWidth !== this.state.vw || window.innerHeight !== this.state.vh) this.setState({ vw: window.innerWidth, vh: window.innerHeight });
    // A section the reader jumped past still has to appear.
    document.querySelectorAll('[data-reveal]').forEach((el) => {
      const id = el.getAttribute('data-reveal');
      if (!this.state.seen[id] && el.getBoundingClientRect().bottom < 0) {
        this.setState((st) => ({ seen: { ...st.seen, [id]: true } }));
        if (id === 'phone') this.setState((st) => ({ ph: { ...st.ph, on: true } }));
      }
    });
    const list = Array.from(document.querySelectorAll('[data-day]')).map((el) => ({ d: +el.getAttribute('data-day'), top: el.getBoundingClientRect().top }));
    if (!list.length) return;
    const line = Math.min(window.innerHeight || 800, 900) * 0.55;
    let idx = -1;
    list.forEach((a, i) => { if (a.top <= line) idx = i; });
    if (idx < 0) { this.setStrip(0); return; }
    if (idx === list.length - 1) { this.setStrip(list[idx].d); return; }
    const a = list[idx], b = list[idx + 1];
    const f = Math.max(0, Math.min(1, (line - a.top) / Math.max(1, b.top - a.top)));
    this.setStrip(Math.round(a.d + f * (b.d - a.d)));
  };
  // ----- taksit
  setTk(patch) { this.setState((s) => ({ tk: { ...s.tk, ...patch } })); }
  onBuy = (e) => { const v = +e.target.value; this.setTk({ buy: v }); };
  onCut = (e) => { const v = +e.target.value; this.setTk({ cut: v }); };
  // ----- quick add
  stopAuto = () => { this.auto = false; };
  focusSoon(id) { this.later(() => { const el = document.getElementById(id); if (el) el.focus({ preventScroll: true }); }, 60); }
  openQa = () => { this.auto = false; this.setState({ qa: true, pal: false }); this.focusSoon('qa-input'); };
  openPal = () => { this.auto = false; this.setState({ pal: true, qa: false, palText: '', palSel: 0 }); this.focusSoon('pal-input'); };
  closeAll = () => this.setState({ qa: false, pal: false });
  demo(line, autoEnter) {
    if (this.state.vw >= 800) this.openQa();
    this.auto = !!autoEnter;
    this.typing = line;
    const step = (i) => {
      if (this.typing !== line) return;
      this.setState({ qaText: line.slice(0, i) });
      if (i < line.length) this.later(() => step(i + 1), 55);
      else if (autoEnter) this.later(() => { if (this.typing === line && this.auto) this.submit(); }, 900);
    };
    this.later(() => step(0), 250);
  }
  onQa = (e) => { this.typing = null; this.auto = false; this.setState({ qaText: e.target.value }); };
  qaKey = (e) => { if (e.key === 'Escape') { e.preventDefault(); this.closeAll(); } };
  submit = (e) => {
    if (e && e.preventDefault) e.preventDefault();
    const q = parseQuick(this.state.qaText);
    if (!(q.amount > 0) || q.problem) return;
    this.typing = null; this.auto = false;
    const id = Date.now() + Math.random();
    const u = TEXT[this.state.lang].u;
    const name = q.note ? q.note.charAt(0).toLocaleUpperCase(this.state.lang) + q.note.slice(1) : u.exp;
    const entry = { id, name, cat: q.cat, amount: q.amount, payee: (q.payee || CASH).name, card: !!(q.payee && q.payee.card), inst: q.inst, day: q.day, open: false };
    this.setState((s) => ({ entries: [entry, ...s.entries].slice(0, 6), qa: false, qaText: '', toast: { id, undo: true, text: (q.day === 'dün' ? u.addedYesterday : u.added) + money(q.amount) + ' ' + (u.cat[q.cat] || q.cat) } }));
    requestAnimationFrame(() => requestAnimationFrame(() => this.setState((s) => ({ entries: s.entries.map((x) => (x.id === id ? { ...x, open: true } : x)) }))));
    this.later(() => this.setState((s) => (s.toast && s.toast.id === id ? { toast: null } : null)), 5000);
  };
  undo = () => this.setState((s) => (s.toast ? { entries: s.entries.filter((x) => x.id !== s.toast.id), toast: null } : null));
  // ----- palette
  cmdList() {
    const s = this.state, u = TEXT[s.lang].u, q = s.palText.trim().toLocaleLowerCase(s.lang);
    const all = [
      { id: 'add', label: u.addExpense, key: 'N', run: () => this.openQa() },
      { id: 'income', label: u.addIncome, key: '', run: () => { this.setState({ pal: false }); this.flash(u.flashIncome); } },
      { id: 'theme', label: s.dark ? u.cmdLight : u.cmdDark, key: '', run: () => { this.setTheme(!s.dark); this.setState({ pal: false }); } },
      { id: 'hide', label: s.hidden ? u.cmdShow : u.cmdHide, key: '', run: () => { this.setState({ hidden: !s.hidden, pal: false }); } },
      { id: 'reset', label: u.cmdReset, key: '', run: () => { this.setState({ entries: [], toast: null, pal: false }); } }
    ];
    return q ? all.filter((c) => c.label.toLocaleLowerCase(s.lang).includes(q)) : all;
  }
  onPal = (e) => this.setState({ palText: e.target.value, palSel: 0 });
  palKey = (e) => {
    const list = this.cmdList(), n = list.length;
    if (e.key === 'Escape') { e.preventDefault(); this.closeAll(); }
    else if (e.key === 'ArrowDown' && n) { e.preventDefault(); this.setState((s) => ({ palSel: (s.palSel + 1) % n })); }
    else if (e.key === 'ArrowUp' && n) { e.preventDefault(); this.setState((s) => ({ palSel: (s.palSel + n - 1) % n })); }
    else if (e.key === 'Enter') { e.preventDefault(); const c = list[this.state.palSel]; if (c) c.run(); }
  };
  winKey = (e) => {
    const k = (e.key || '').toLowerCase();
    if (k === 'escape') { this.closeAll(); return; }
    if ((e.metaKey || e.ctrlKey) && k === 'k') { e.preventDefault(); this.openPal(); return; }
    if (e.target && e.target.tagName === 'INPUT') return;
    if (k === 'n' && !e.metaKey && !e.ctrlKey && !e.altKey) { e.preventDefault(); this.openQa(); }
  };
  // ----- phone
  setPh(patch) { this.setState((s) => ({ ph: { ...s.ph, ...patch } })); }
  phSpentBy(name) { return this.state.ph.cats[name] || 0; }
  phAmtNum() { const v = parseFloat((this.state.ph.amt || '0').replace(',', '.')); return Number.isFinite(v) ? v : 0; }
  phOpenKind = (kind) => () => {
    const pay = kind === 'Gelir' ? 'Maaş hesabı' : 'Nakit', cat = kind === 'Gelir' ? 'Maaş' : 'Market';
    this.setPh({ sheet: true, kind, amt: '', pay, cat });
  };
  phSwitch = (kind) => () => { const ph = this.state.ph; if (ph.kind !== kind) this.setPh({ kind, pay: kind === 'Gelir' ? 'Maaş hesabı' : 'Nakit', cat: kind === 'Gelir' ? 'Maaş' : 'Market' }); };
  phKey = (k) => {
    const cur = this.state.ph.amt;
    let next = cur;
    if (k === 'del') next = cur.slice(0, -1);
    else if (k === ',') { if (!cur.includes(',')) next = (cur || '0') + ','; }
    else if (cur.replace(',', '').length < 7 && !(cur.includes(',') && cur.split(',')[1].length >= 2)) next = cur === '0' ? k : cur + k;
    this.setPh({ amt: next });
  };
  phSave = () => {
    const ph = this.state.ph, n = this.phAmtNum();
    if (!(n > 0)) return;
    const card = (PAYEES.find((x) => x.name === ph.pay) || CASH).card;
    const patch = ph.kind === 'Gelir' ? { inc: ph.inc + n, acct: ph.acct + n } : { exp: ph.exp + n, acct: ph.acct - (card ? 0 : n), cats: { ...ph.cats, [ph.cat]: (ph.cats[ph.cat] || 0) + n } };
    this.setPh({ ...patch, sheet: false });
    this.later(() => this.setPh({ amt: '' }), 400);
  };
  phReplay = () => { this.setPh({ on: false }); this.later(() => this.setPh({ on: true }), 80); };
  rvStyle(on, order, gate) {
    if (!gate) return '';
    if (on) return 'opacity:1;transform:none;transition:' + (this.rm ? 'none' : 'transform 950ms ' + SPRING + ' ' + (order * 70) + 'ms,opacity 400ms ease-out ' + (order * 70) + 'ms') + ';';
    return 'opacity:0;transform:translateY(16px) scale(.965);transition:none;';
  }
  digits(n, base, show, hid, settled) {
    const neg = n < 0;
    const str = fmt(n);
    const out = [];
    let pos = 0;
    for (let i = str.length - 1; i >= 0; i--) {
      const ch = str[i];
      if (ch >= '0' && ch <= '9') {
        const y = !show ? 0 : (hid ? 10 : +ch);
        out.push({ d: true, s: false, ch, y: (-y) + 'em', delay: (settled || this.rm ? 0 : base) + pos * 35 });
        pos++;
      } else out.push({ d: false, s: true, ch, y: '0em', delay: 0 });
    }
    if (neg) out.push({ d: false, s: true, ch: '−', y: '0em', delay: 0 });
    return out;
  }
  renderVals() {
    const s = this.state, rm = this.rm, ph = s.ph;
    const t = TEXT[s.lang], d = t.d, u = t.u, cn = (n) => u.cat[n] || n, dm = (day, mi) => u.dm(day, t.short[mi]);
    const pn = (n) => ({ 'Kart 1': d.card1, 'Kart 2': d.card2, 'Nakit': d.cash, 'Maaş hesabı': d.salary }[n] || n);
    const p = s.dark ? DARK : LIGHT;
    const hid = s.hidden;
    const m = (n) => (hid ? '₺***' : money(n));
    const vw = s.vw, vh = s.vh, showWin = vw >= 800, winScale = Math.min(1, (Math.min(vw, 1168) - 48) / 1120), winVisible = Math.max(480, Math.min(1000, vh - 230));
    const pad = vw <= 520 ? 12 : 40, phScale = Math.max(0.55, Math.min(0.88, (Math.min(vw, 1120) - 48 - 2 * pad - 18) / 390, Math.max(0.7, (vh - 242) / 844)));

    // ----- hero window figures. A card purchase does not touch the accounts; an installment purchase counts its first part this month.
    const eff = s.entries.map((e) => ({ ...e, month: e.inst > 1 ? Math.round(e.amount / e.inst) : e.amount }));
    const sum = eff.reduce((a, e) => a + e.month, 0);
    const acctSum = eff.reduce((a, e) => a + (e.card ? 0 : e.amount), 0);
    const left = 20157 - sum, acct = 77470 - acctSum;
    const nakit = 705 - eff.filter((e) => e.payee === 'Nakit').reduce((a, e) => a + e.amount, 0);
    const maas = 76765 - eff.filter((e) => e.payee === 'Maaş hesabı').reduce((a, e) => a + e.amount, 0);
    const todaySum = eff.filter((e) => e.day === 'bugün').reduce((a, e) => a + e.month, 0);
    const daily = BASE.map((h, i) => (i === TODAY ? h + Math.min(44, todaySum / 12) : h));
    let run = 0;
    const cum = daily.map((h, i) => (i <= TODAY ? (run += h) : run));
    const top = cum[TODAY];
    const heights = s.mode === 'daily' ? daily : cum.map((c, i) => (i <= TODAY ? Math.max(2, (c / top) * 56) : 2));
    const bars = heights.map((h, i) => ({ h: s.introOn ? Math.max(2, Math.round(h)) : 0, c: i === TODAY ? p.accent : p.bar, delay: (s.introDone || rm ? 0 : 200) + i * 22 }));
    const spentBy = (name) => BUDGETS.find((b) => b.name === name).spent + eff.filter((e) => e.cat === name).reduce((a, e) => a + e.month, 0);
    const rings = BUDGETS.map((b, i) => {
      const spent = spentBy(b.name), frac = Math.min(1, spent / b.limit), over = spent > b.limit, near = !over && frac >= 0.85;
      return { name: cn(b.name), off: s.introOn ? 163.4 * (1 - frac) : 163.4, color: over ? p.danger : near ? p.warnInk : p.text, ink: over ? p.dangerInk : near ? p.warnInk : p.text, label: hid ? '₺***' : over ? u.over(money(spent - b.limit)) : u.leftOf(money(b.limit - spent)), delay: (s.introDone || rm ? 0 : 450) + i * 60 };
    });
    const rows = eff.filter((e) => e.day === 'bugün').map((e) => ({ name: e.name, icon: CAT_ICON[e.cat] || 'ellipsis', sub: cn(e.cat) + ' · ' + pn(e.payee), amount: hid ? '−₺***' : '−' + money(e.amount), maxH: e.open ? 64 : 0, op: e.open ? 1 : 0 }))
      .concat([{ name: d.coffee, icon: 'utensils', sub: cn('Yemek') + ' · ' + d.cash, amount: hid ? '−₺***' : '−₺95', maxH: 64, op: 1 }]);

    const catBase = { Kira: 15000, Market: 5420, Elektronik: 2000, Giyim: 1690, Yemek: 1665, Ulaşım: 1180, Eğlence: 460, Fatura: 449, Sağlık: 380, Abonelik: 99 };
    eff.forEach((e) => { catBase[e.cat] = (catBase[e.cat] || 0) + e.month; });
    const catSorted = Object.entries(catBase).sort((x, y) => y[1] - x[1]).slice(0, 10);
    const catMax = catSorted[0][1];
    const catRows = catSorted.map(([name, amt]) => ({ name: cn(name), amount: m(amt), frac: s.introOn ? Math.max(0.02, amt / catMax) : 0 }));
    const overN = BUDGETS.filter((b) => spentBy(b.name) > b.limit).length;

    // ----- quick add
    const q = parseQuick(s.qaText);
    const tone = { amt: ['#E9EEFC', '#2D5BE3'], cat: ['#FFF3D6', '#865600'], pay: ['#E8F6EE', '#0F7A47'], inst: [p.tray, p.ink2], day: [p.tray, p.ink2] };
    const toneDark = { amt: ['#1E2644', '#7D9BFF'], cat: ['#33260A', '#FFC95C'], pay: ['#12291E', '#3DD68C'], inst: [p.tray, p.ink2], day: [p.tray, p.ink2] };
    const tn = s.dark ? toneDark : tone;
    const segs = (q.segs.length ? q.segs : []).map((sg) => ({ text: sg.text, bg: sg.type ? tn[sg.type][0] : 'transparent', ink: sg.type ? tn[sg.type][1] : p.text }));
    const chipOn = (k) => ({ bg: tn[k][0], ink: tn[k][1] });
    const chipOff = { bg: p.tray, ink: p.muted };
    const qaChips = [
      { label: q.amount > 0 ? '₺' + fmt(q.amount) : u.amount, ...(q.amount > 0 ? chipOn('amt') : chipOff) },
      { label: cn(q.cat), ...(q.explicitCat ? chipOn('cat') : chipOff) },
      { label: q.payee ? pn(q.payee.name) : d.cash, ...(q.hasPayee ? chipOn('pay') : chipOff) },
      { label: q.day === 'dün' ? u.yesterday : u.today, ...(q.hasDay ? chipOn('day') : chipOff) }
    ];
    if (q.inst > 1) qaChips.push({ label: u.inst(q.inst), ...chipOn('inst') });
    if (q.problem) qaChips.push({ label: q.problem === 'card' ? d.probCard : d.probBig, bg: s.dark ? '#34191C' : '#FDECEC', ink: p.dangerInk });
    const canAdd = q.amount > 0 && !q.problem;

    // ----- palette
    const cmds = this.cmdList().map((c, i) => ({ label: c.label, key: c.key, bg: i === s.palSel ? p.rowHi : 'transparent', run: c.run }));

    // ----- hero art
    const aFront = s.front === 0;
    const segsI = [0, 1, 2, 3, 4, 5].map((i) => ({ v: i < s.paid ? 1 : 0, delay: rm ? 0 : (i === s.paid - 1 ? 0 : i * 60) }));
    const meterOn = !s.sr || s.seen.more;
    const meters = BUDGETS.map((b, i) => {
      const frac = Math.min(1, b.spent / b.limit), over = b.spent > b.limit, near = !over && frac >= 0.85;
      return { name: cn(b.name), text: over ? u.over('₺' + (b.spent - b.limit)) : u.leftOf('₺' + fmt(b.limit - b.spent)), ink: over ? 'var(--danger)' : near ? 'var(--warn)' : 'var(--text)', color: over ? 'var(--danger-bar)' : near ? 'var(--warn)' : 'var(--text)', v: meterOn ? frac : 0, delay: 500 + i * 60 };
    });
    const goals = SAVINGS.map((g, i) => ({ name: d[g.key], text: '₺' + fmt(g.saved) + ' / ₺' + fmt(g.target), v: meterOn ? g.saved / g.target : 0, delay: 620 + i * 60 }));
    const debts = [{ name: u.bankLoan, text: '₺18.000', v: meterOn ? 0.5 : 0, delay: 500 }, { name: u.personal, text: '₺1.500', v: meterOn ? 0.3 : 0, delay: 560 }];

    // ----- phone
    const pOn = ph.on || !s.sr;
    const pStyle = (o) => (!s.sr && !rm ? '' : this.rvStyle(pOn || rm, o, true));
    const phv = { h: pStyle(0), a: pStyle(1), b: pStyle(2), c: pStyle(3), d: pStyle(4), e: pStyle(5) };
    const pLeft = 20157 - ph.exp + ph.inc;
    const pDaily = BASE.map((h, i) => (i === TODAY ? h + Math.min(30, ph.exp / 14) : h));
    const phBars = pDaily.map((h, i) => ({ h: pOn ? Math.max(2, Math.round(h * 0.95)) : 0, c: i === TODAY ? p.accent : p.bar, delay: (rm ? 0 : 250) + i * 22 }));
    const phRings = BUDGETS.map((b, i) => {
      const spent = b.spent + this.phSpentBy(b.name), frac = Math.min(1, spent / b.limit), over = spent > b.limit, near = !over && frac >= 0.85;
      return { name: cn(b.name), color: over ? p.danger : near ? p.warnInk : p.text, off: pOn ? 163.4 * (1 - frac) : 163.4, delay: (rm ? 0 : 500) + i * 60, over };
    });
    const phOverN = phRings.filter((r) => r.over).length;
    const phAmtStr = (() => { const [i, d] = ph.amt.split(','); const g = i.replace(/\B(?=(\d{3})+(?!\d))/g, '.'); return d === undefined ? g : g + ',' + d; })();
    const incomeKind = ph.kind === 'Gelir';
    const EXP_CATS = [['Market', 'shopping-cart'], ['Yemek', 'utensils'], ['Ulaşım', 'car'], ['Fatura', 'receipt'], ['Giyim', 'shirt'], ['Sağlık', 'heart-pulse'], ['Elektronik', 'tv'], ['Eğlence', 'ticket']];
    const INC_CATS = [['Maaş', 'briefcase'], ['Serbest', 'laptop'], ['Hediye', 'gift'], ['Diğer', 'ellipsis']];
    const phCats = (incomeKind ? INC_CATS : EXP_CATS).map(([name, icon]) => ({ name: cn(name), icon, on: ph.cat === name, run: () => this.setPh({ cat: name }) }));
    const SKIN = { 'Kart 1': ['linear-gradient(to bottom right, #2B2D34, #121317 58%, #1E2026)', '#fff', '•• 4821', '#34363E'], 'Kart 2': ['linear-gradient(to bottom right, #2A6355, #163D34 60%, #215145)', '#fff', '•• 0937', '#2A5A4E'] };
    const phPays = [PAYEES[1], PAYEES[2], PAYEES[0], PAYEES[3]].filter((x) => !(incomeKind && x.card)).map((x) => {
      const sk = SKIN[x.name], balText = x.name === 'Maaş hesabı' ? '₺76.765' : '₺705';
      return { name: pn(x.name), sub: sk ? sk[2] : balText, on: ph.pay === x.name, run: () => this.setPh({ pay: x.name }),
        style: sk ? 'background: ' + sk[0] + '; color: ' + sk[1] + '; border: 1px solid ' + sk[3] : 'background: ' + p.card + '; color: ' + p.text + '; border: 1px solid ' + p.line };
    });
    const phAmtN = this.phAmtNum();
    // ----- month strip
    const sd = s.strip.day;
    const stripBars = BASE.map((h, i) => { const d = i + 1, fut = d > 24; return { h: fut ? 5 : Math.max(3, Math.round(h * 0.5)), c: d === sd ? 'var(--accent)' : d < sd ? 'var(--disabled)' : fut ? 'var(--tray)' : 'var(--line)' }; });

    // ----- taksit and ekstre
    const tk = s.tk;
    const plan = taksitPlan(tk.buy, tk.cut, tk.n);
    const tkCols = plan.months.map((m, j) => {
      const has = m.part >= 0;
      return { name: t.short[m.month], cx: ((m.cutDay - 1) / (m.days - 1)) * 100, bx: ((tk.buy - 1) / 29) * 100, bo: j === 0 ? 1 : 0, cutText: t.tkCutOn(m.cutDay, t.short[m.month]),
        amt: has ? '₺' + fmt(1200 / tk.n) : '', sub: has ? (tk.n > 1 ? t.tkPartOf(m.part + 1, tk.n) : t.tkOnce) : '', bg: has ? 'var(--accent-soft)' : 'transparent', ink: has ? 'var(--accent)' : 'var(--placeholder)', bd: has ? 'transparent' : 'var(--line)', tf: has ? 'none' : 'scale(.96)' };
    });
    const firstMon = t.months[plan.firstMonth];
    const tkCounts = [1, 3, 6].map((n) => ({ label: String(n), on: tk.n === n, run: () => this.setTk({ n }) }));

    const rv = { h1: this.rvStyle(s.introOn, 0, s.ready), lead: this.rvStyle(s.introOn, 1, s.ready), cta: this.rvStyle(s.introOn, 2, s.ready),
      artA: this.rvStyle(s.introOn, 2, s.ready), artB: this.rvStyle(s.introOn, 3, s.ready), artC: this.rvStyle(s.introOn, 5, s.ready), artD: this.rvStyle(s.introOn, 6, s.ready),
      chips: this.rvStyle(s.introOn, 3, s.ready), tA: this.rvStyle(s.introOn, 4, s.ready), tD: this.rvStyle(s.introOn, 5, s.ready), tB: this.rvStyle(s.introOn, 6, s.ready), tC: this.rvStyle(s.introOn, 7, s.ready) };
    Object.keys(SECTION_ORDER).forEach((id) => SECTION_ORDER[id].forEach((k, i) => { rv[k] = this.rvStyle(!!s.seen[id], i, s.sr); }));

    return {
      t, d, u, cn, dm, p, rv, phv, markOn: s.markOn, menuOpen: s.menu, toggleMenu: this.toggleMenu, closeMenu: this.closeMenu, artRef: this.artRef, artScale: Math.min(1, (s.artW || Math.min(460, s.vw - 48)) / 460), note: t.kbdNote + ' ' + t.demoNote, spring: SPRING, stackTxt: '0\n1\n2\n3\n4\n5\n6\n7\n8\n9\n*', rollMs: rm ? 0 : 700, cardMs: rm ? 0 : 450,
      isTr: s.lang === 'tr', isEn: s.lang === 'en', langX: s.lang === 'tr' ? '0px' : '44px',
      setTr: () => this.setLang('tr'), setEn: () => this.setLang('en'),
      // hero art
      zA: aFront ? 3 : 1, zB: aFront ? 1 : 3,
      tfA: aFront ? 'rotate(-3deg) translate(8px,-8px)' : 'rotate(-9deg)', tfB: aFront ? 'rotate(7deg)' : 'rotate(1deg) translate(-8px,-12px)',
      swapCards: () => this.setState({ front: aFront ? 1 : 0 }), ringOff: s.introOn ? 163.4 * (1 - 0.903) : 163.4,
      // window
      winKey: this.winKey, stopAuto: this.stopAuto, openQa: this.openQa, openPal: this.openPal, closeAll: this.closeAll,
      chips: SAMPLES[s.lang].map((label) => ({ label, run: () => { this.auto = false; this.demo(label, false); } })),
      hasEntries: s.entries.length > 0, reset: () => this.setState({ entries: [], toast: null }),
      navPill: s.navPill, navMs: rm ? 0 : 350, hid, hidden: hid, phPad: pad, showWin, winVisible, winScale, phScale, stub: () => this.flash(u.flashScreen),
      toggleHidden: () => this.setState({ hidden: !hid }), eyeOpen: hid ? 0 : 1, eyeShut: hid ? 1 : 0,
      dark: s.dark, toggleDark: () => this.setTheme(!s.dark),
      leftDigits: this.digits(left, 160 + 4 * 70, s.introOn, hid, s.introDone), acctDigits: this.digits(acct, 160 + 5 * 70, s.introOn, hid, s.introDone),
      inc: m(48500), outc: m(28343 + sum), vs: u.vs(hid ? '−₺***' : '−' + money(1453 + sum)), gelenDelta: '+' + m(6500), gidenDelta: '+' + m(7953 + sum),
      overNote: overN ? u.exceeded(overN) : '', catRows, onayH: s.wOnay ? 0 : 120, onayOp: s.wOnay ? 0 : 1, onayDone: s.wOnay, confirmOnay: () => { this.setState({ wOnay: true }); this.flash(d.electric + ' ' + u.confirmed + ' · ' + money(910)); },
      detailed: () => { this.closeAll(); this.flash(u.flashDetailed); },
      isDaily: s.mode === 'daily', isCum: s.mode === 'cum', modeX: s.mode === 'daily' ? '0px' : '82px',
      setDaily: () => this.setState({ mode: 'daily' }), setCum: () => this.setState({ mode: 'cum' }),
      bars, rings, rows, acctBar: s.introOn ? 0.97 : 0, maas: m(maas), nakit: m(nakit),
      // overlays
      scrimOp: s.qa || s.pal ? 1 : 0, scrimPe: s.qa || s.pal ? 'auto' : 'none', scrimMs: rm ? 0 : s.qa || s.pal ? 350 : 250, panMs: rm ? 0 : 300,
      qaOp: s.qa ? 1 : 0, qaTf: s.qa ? 'none' : 'translateY(-8px) scale(.98)', qaPe: s.qa ? 'auto' : 'none', qaVis: s.qa ? 'visible' : 'hidden', qaVd: s.qa || rm ? 0 : 300,
      palOp: s.pal ? 1 : 0, palTf: s.pal ? 'none' : 'translateY(-8px) scale(.98)', palPe: s.pal ? 'auto' : 'none', palVis: s.pal ? 'visible' : 'hidden', palVd: s.pal || rm ? 0 : 300,
      qaText: s.qaText, onQa: this.onQa, qaKey: this.qaKey, submit: this.submit, segs, qaChips,
      addBg: canAdd ? p.accent : p.tray, addInk: canAdd ? p.onAccent : p.muted,
      palText: s.palText, onPal: this.onPal, palKey: this.palKey, cmds,
      toastText: s.toast ? s.toast.text : '', toastUndo: !!(s.toast && s.toast.undo), toastH: s.toast ? 60 : 0, toastOp: s.toast ? 1 : 0, undo: this.undo,
      // month strip
      stripH: s.strip.on ? 52 : 0, stripOp: s.strip.on ? 1 : 0, stripBars,
      stripDay: sd ? sd + ' ' + t.mo + (sd > 24 ? ' · ' + t.est : '') : '', stripEst: sd > 24 ? '~' : '',
      stripDigits: this.digits(bal(sd || 1), 0, true, false, true), scrubMs: rm ? 0 : 180,
      // taksit
      tkBuy: tk.buy, tkCut: tk.cut, tkBuyText: tk.buy + ' ' + t.mo, tkCutText: t.tkDay(tk.cut), onBuy: this.onBuy, onCut: this.onCut, tkCounts, tkPillX: ([1, 3, 6].indexOf(tk.n) * 48) + 'px', tkCols,
      tkNote1: tk.n > 1 ? t.tkFirst(firstMon) : t.tkSingle(firstMon), tkNote2: tk.n > 1 ? t.tkBudget(firstMon) : t.tkBudget1,
      // features
      segsI, instText: s.paid >= 6 ? u.instDone : u.instLeft(s.paid, 6 - s.paid) + money((6 - s.paid) * 2000),
      instBtn: s.paid >= 6 ? t.again : t.pay, payInst: () => this.setState({ paid: s.paid >= 6 ? 1 : s.paid + 1 }),
      recH: s.confirmed ? 0 : 70, recOp: s.confirmed ? 0 : 1, rtH: s.confirmed ? 56 : 0, rtOp: s.confirmed ? 1 : 0,
      confirmRec: () => this.setState({ confirmed: true }), undoRec: () => this.setState({ confirmed: false }),
      meters, debts, goals,
      // phone
      phDigits: this.digits(pLeft, 160 + 3 * 70, pOn, false, s.introDone && !!(ph.exp || ph.inc)), phBars, phRings, phOver: phOverN ? u.exceeded(phOverN) : '',
      phIn: fmt(48500 + ph.inc), phInDelta: fmt(6500 + ph.inc), phOut: fmt(28343 + ph.exp), phOutDelta: fmt(7953 + ph.exp),
      phAcctDigits: this.digits(77470 + ph.acct, 160 + 4 * 70, pOn, false, s.introDone && !!ph.acct), phBar: pOn ? 0.97 : 0,
      phMaas: fmt(76765), phNakit: fmt(705),
      phOnayH: ph.confirmed ? 0 : 110, phOnayOp: ph.confirmed ? 0 : 1, phConfirm: () => this.setPh({ confirmed: true }),
      phOpenExpense: this.phOpenKind('Gider'), phOpenIncome: this.phOpenKind('Gelir'), phKindExpense: this.phSwitch('Gider'), phKindIncome: this.phSwitch('Gelir'),
      phClose: () => this.setPh({ sheet: false }), phScrimOp: ph.sheet ? 1 : 0, phScrimPe: ph.sheet ? 'auto' : 'none', phSheetY: ph.sheet ? '0%' : '105%', phSheetMs: rm ? 0 : 380,
      ph: { kind: ph.kind, amt: phAmtStr }, phCats, phPays, phKey: this.phKey, phCanSave: phAmtN > 0, phSave: this.phSave, phReplay: this.phReplay,
      // log
      releases: s.releases.map((r) => ({ v: r.v, date: releaseDate(r.date, s.lang), items: releaseItems(r, s.lang) })),
      early: t.early(s.releases[0] && s.releases[0].v)
    };
  }
}
