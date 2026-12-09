import { Component } from './vendor/preact.module.js';
import { TEXT } from './text.js';
import { view } from './view.js';
import { SPRING, LIGHT, DARK, BASE, TODAY, BUDGETS, CASH, fmt, money, SECTION_ORDER, bal, SAMPLES, parseQuick, taksitPlan } from './logic.js';

const initialLang = () => {
  try { const saved = localStorage.getItem('melfi-site-lang'); if (saved === 'tr' || saved === 'en') return saved; } catch (e) { /* storage may be blocked */ }
  return (navigator.language || 'tr').toLowerCase().startsWith('tr') ? 'tr' : 'en';
};

export class Page extends Component {
  state = { lang: initialLang(), ready: false, introOn: false, introDone: false, sr: false, seen: {}, dark: false, hidden: false, mode: 'daily', entries: [], front: 0,
    qa: false, qaText: '', pal: false, palText: '', palSel: 0, toast: null,
    strip: { on: false, day: 0 }, tk: { buy: 24, cut: 20, n: 3 },
    paid: 1, confirmed: false, logOpen: false,
    ph: { on: false, sheet: false, amt: 450, cat: 'Market', added: 0, confirmed: false } };
  timers = [];
  later(fn, ms) { const id = setTimeout(fn, ms); this.timers.push(id); return id; }
  render() { return view(this.renderVals()); }
  setLang = (lang) => {
    try { localStorage.setItem('melfi-site-lang', lang); } catch (e) { /* storage may be blocked */ }
    document.documentElement.lang = lang;
    this.setState({ lang });
  };
  componentDidMount() {
    document.documentElement.lang = this.state.lang;
    this.rm = !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    document.addEventListener('scroll', this.onScroll, true);
    window.addEventListener('resize', this.onScroll);
    if (this.rm) { this.setState({ introOn: true, introDone: true, ph: { ...this.state.ph, on: true } }); return; }
    this.setState({ ready: true });
    requestAnimationFrame(() => requestAnimationFrame(() => this.setState({ introOn: true })));
    this.later(() => this.setState({ introDone: true }), 3000);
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
    this.later(() => { if (this.auto) this.demo(SAMPLES[2], true); }, 3800);
  }
  componentWillUnmount() {
    this.timers.forEach(clearTimeout); if (this.io) this.io.disconnect();
    document.removeEventListener('scroll', this.onScroll, true); window.removeEventListener('resize', this.onScroll);
  }
  // ----- the month strip: the page is the month, the strip follows the entry the reader is on
  setStrip(day) {
    const on = day > 0;
    this.setState((s) => (s.strip.on === on && s.strip.day === day ? null : { strip: { on, day } }));
  }
  onScroll = () => {
    this.scrolled = true;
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
  focusSoon(id) { this.later(() => { const el = document.getElementById(id); if (el) el.focus(); }, 60); }
  openQa = () => { this.auto = false; this.setState({ qa: true, pal: false }); this.focusSoon('qa-input'); };
  openPal = () => { this.auto = false; this.setState({ pal: true, qa: false, palText: '', palSel: 0 }); this.focusSoon('pal-input'); };
  closeAll = () => this.setState({ qa: false, pal: false });
  demo(line, autoEnter) {
    this.openQa();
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
    const name = q.note ? q.note.charAt(0).toLocaleUpperCase('tr') + q.note.slice(1) : 'Gider';
    const entry = { id, name, cat: q.cat, amount: q.amount, payee: (q.payee || CASH).name, card: !!(q.payee && q.payee.card), inst: q.inst, day: q.day, open: false };
    this.setState((s) => ({ entries: [entry, ...s.entries].slice(0, 6), qa: false, qaText: '', toast: { id, text: (q.day === 'dün' ? 'Dün’e eklendi · ' : 'Gider eklendi · ') + money(q.amount) + ' ' + q.cat } }));
    requestAnimationFrame(() => requestAnimationFrame(() => this.setState((s) => ({ entries: s.entries.map((x) => (x.id === id ? { ...x, open: true } : x)) }))));
    this.later(() => this.setState((s) => (s.toast && s.toast.id === id ? { toast: null } : null)), 5000);
  };
  undo = () => this.setState((s) => (s.toast ? { entries: s.entries.filter((x) => x.id !== s.toast.id), toast: null } : null));
  // ----- palette
  cmdList() {
    const s = this.state, q = s.palText.trim().toLocaleLowerCase('tr');
    const all = [
      { id: 'add', label: 'Gider ekle', key: 'N', run: () => this.openQa() },
      { id: 'income', label: 'Gelir ekle', key: '', run: () => { const id = Date.now(); this.setState({ pal: false, toast: { id, text: 'Uygulamada burada gelir formu açılır.' } }); this.later(() => this.setState((t) => (t.toast && t.toast.id === id ? { toast: null } : null)), 4000); } },
      { id: 'theme', label: s.dark ? 'Açık temaya geç' : 'Koyu temaya geç', key: '', run: () => { this.setState({ dark: !s.dark, pal: false }); } },
      { id: 'hide', label: s.hidden ? 'Tutarları göster' : 'Tutarları gizle', key: '', run: () => { this.setState({ hidden: !s.hidden, pal: false }); } },
      { id: 'reset', label: 'Demo verisini sıfırla', key: '', run: () => { this.setState({ entries: [], toast: null, pal: false }); } }
    ];
    return q ? all.filter((c) => c.label.toLocaleLowerCase('tr').includes(q)) : all;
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
  phSave = () => {
    const s = this.state.ph;
    this.setPh({ sheet: false, added: s.added + s.amt });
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
    const t = TEXT[s.lang];
    const p = s.dark ? DARK : LIGHT;
    const hid = s.hidden;
    const m = (n) => (hid ? '₺***' : money(n));

    // ----- hero window figures. A card purchase does not touch the accounts; an instalment purchase counts its first part this month.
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
      return { name: b.name, off: s.introOn ? 163.4 * (1 - frac) : 163.4, color: over ? p.danger : near ? p.warnInk : p.text, ink: over ? p.dangerInk : near ? p.warnInk : p.text, label: hid ? '₺***' : over ? money(spent - b.limit) + ' aşıldı' : money(b.limit - spent) + ' kaldı', delay: (s.introDone || rm ? 0 : 450) + i * 60 };
    });
    const rows = eff.filter((e) => e.day === 'bugün').map((e) => ({ name: e.name, sub: e.cat + ' · ' + e.payee + (e.inst > 1 ? ' · ' + e.inst + ' taksit' : ''), amount: hid ? '−₺***' : '−' + money(e.amount), maxH: e.open ? 64 : 0, op: e.open ? 1 : 0 }))
      .concat([{ name: 'Kahve', sub: 'Yemek · Nakit', amount: hid ? '−₺***' : '−₺95', maxH: 64, op: 1 }]);

    // ----- quick add
    const q = parseQuick(s.qaText);
    const tone = { amt: ['#E9EEFC', '#2D5BE3'], cat: ['#FFF3D6', '#865600'], pay: ['#E8F6EE', '#0F7A47'], inst: [p.tray, p.ink2], day: [p.tray, p.ink2] };
    const toneDark = { amt: ['#1E2644', '#7D9BFF'], cat: ['#33260A', '#FFC95C'], pay: ['#12291E', '#3DD68C'], inst: [p.tray, p.ink2], day: [p.tray, p.ink2] };
    const tn = s.dark ? toneDark : tone;
    const segs = (q.segs.length ? q.segs : []).map((sg) => ({ text: sg.text, bg: sg.type ? tn[sg.type][0] : 'transparent', ink: sg.type ? tn[sg.type][1] : p.text }));
    const chipOn = (k) => ({ bg: tn[k][0], ink: tn[k][1] });
    const chipOff = { bg: p.tray, ink: p.muted };
    const qaChips = [
      { label: q.amount > 0 ? '₺' + fmt(q.amount) : 'Tutar', ...(q.amount > 0 ? chipOn('amt') : chipOff) },
      { label: q.cat, ...(q.explicitCat ? chipOn('cat') : chipOff) },
      { label: q.payee ? q.payee.name : 'Nakit', ...(q.hasPayee ? chipOn('pay') : chipOff) },
      { label: q.day === 'dün' ? 'Dün' : 'Bugün', ...(q.hasDay ? chipOn('day') : chipOff) }
    ];
    if (q.inst > 1) qaChips.push({ label: q.inst + ' taksit', ...chipOn('inst') });
    if (q.problem) qaChips.push({ label: q.problem, bg: s.dark ? '#34191C' : '#FDECEC', ink: p.dangerInk });
    const canAdd = q.amount > 0 && !q.problem;

    // ----- palette
    const cmds = this.cmdList().map((c, i) => ({ label: c.label, key: c.key, bg: i === s.palSel ? p.rowHi : 'transparent', run: c.run }));

    // ----- hero art
    const aFront = s.front === 0;
    const segsI = [0, 1, 2, 3, 4, 5].map((i) => ({ v: i < s.paid ? 1 : 0, delay: rm ? 0 : (i === s.paid - 1 ? 0 : i * 60) }));
    const meterOn = !s.sr || s.seen.more;
    const meters = BUDGETS.map((b, i) => {
      const frac = Math.min(1, b.spent / b.limit), over = b.spent > b.limit, near = !over && frac >= 0.85;
      return { name: b.name, text: over ? '₺' + (b.spent - b.limit) + ' aşıldı' : '₺' + fmt(b.limit - b.spent) + ' kaldı', ink: over ? '#B4262C' : near ? '#865600' : '#16171B', color: over ? '#E5484D' : near ? '#865600' : '#16171B', v: meterOn ? frac : 0, delay: 500 + i * 60 };
    });
    const debts = [{ name: 'Banka kredisi · 12/24', text: '₺18.000', v: meterOn ? 0.5 : 0, delay: 500 }, { name: 'Kişisel borç', text: '₺1.500', v: meterOn ? 0.3 : 0, delay: 560 }];

    // ----- phone
    const pOn = ph.on || !s.sr;
    const pStyle = (o) => (!s.sr && !rm ? '' : this.rvStyle(pOn || rm, o, true));
    const phv = { h: pStyle(0), a: pStyle(1), b: pStyle(2), c: pStyle(3), d: pStyle(4), e: pStyle(5) };
    const pLeft = 20157 - ph.added;
    const pToday = Math.min(34, ph.added / 14);
    const pDaily = BASE.map((h, i) => (i === TODAY ? h + pToday : h));
    const phBars = pDaily.map((h, i) => ({ h: pOn ? Math.max(2, Math.round(h * 0.7)) : 0, c: i === TODAY ? '#2D5BE3' : '#D3D6DE', delay: (rm ? 0 : 250) + i * 22 }));
    const phRings = BUDGETS.map((b, i) => {
      const spent = b.spent + (b.name === ph.cat ? ph.added : 0), frac = Math.min(1, spent / b.limit), over = spent > b.limit, near = !over && frac >= 0.85;
      return { color: over ? '#E5484D' : near ? '#865600' : '#16171B', off: pOn ? 163.4 * (1 - frac) : 163.4, delay: (rm ? 0 : 500) + i * 60 };
    });
    const amtOpts = [95, 450, 1200];
    const amtChips = amtOpts.map((a) => ({ label: '₺' + fmt(a), bg: ph.amt === a ? '#2D5BE3' : '#F3F4F6', ink: ph.amt === a ? '#fff' : '#16171B', run: () => this.setPh({ amt: a }) }));
    const catChips = BUDGETS.map((b) => ({ label: b.name, bg: ph.cat === b.name ? '#16171B' : '#F3F4F6', ink: ph.cat === b.name ? '#fff' : '#16171B', run: () => this.setPh({ cat: b.name }) }));

    // ----- month strip
    const sd = s.strip.day;
    const stripBars = BASE.map((h, i) => { const d = i + 1, fut = d > 24; return { h: fut ? 5 : Math.max(3, Math.round(h * 0.5)), c: d === sd ? '#2D5BE3' : d < sd ? '#B4B7BF' : fut ? '#EEF0F4' : '#E4E5E9' }; });

    // ----- taksit and ekstre
    const tk = s.tk;
    const plan = taksitPlan(tk.buy, tk.cut, tk.n);
    const tkCols = plan.months.map((m, j) => {
      const has = m.part >= 0;
      return { name: t.short[m.month], cx: ((m.cutDay - 1) / (m.days - 1)) * 100, bx: ((tk.buy - 1) / 29) * 100, bo: j === 0 ? 1 : 0, cutText: t.tkCutOn(m.cutDay, t.short[m.month]),
        amt: has ? '₺' + fmt(1200 / tk.n) : '', sub: has ? (tk.n > 1 ? (m.part + 1) + '. ' + t.tkPart : t.tkOnce) : '', bg: has ? '#E9EEFC' : 'transparent', ink: has ? '#2D5BE3' : '#9A9DA6', bd: has ? 'transparent' : '#E4E5E9', tf: has ? 'none' : 'scale(.96)' };
    });
    const firstMon = t.months[plan.firstMonth];
    const tkCounts = [1, 3, 6].map((n) => ({ label: String(n), on: tk.n === n, run: () => this.setTk({ n }) }));

    const rv = { h1: this.rvStyle(s.introOn, 0, s.ready), lead: this.rvStyle(s.introOn, 1, s.ready), cta: this.rvStyle(s.introOn, 2, s.ready),
      artA: this.rvStyle(s.introOn, 2, s.ready), artB: this.rvStyle(s.introOn, 3, s.ready), artC: this.rvStyle(s.introOn, 5, s.ready), artD: this.rvStyle(s.introOn, 6, s.ready),
      chips: this.rvStyle(s.introOn, 3, s.ready), tA: this.rvStyle(s.introOn, 4, s.ready), tD: this.rvStyle(s.introOn, 5, s.ready), tB: this.rvStyle(s.introOn, 6, s.ready), tC: this.rvStyle(s.introOn, 7, s.ready) };
    Object.keys(SECTION_ORDER).forEach((id) => SECTION_ORDER[id].forEach((k, i) => { rv[k] = this.rvStyle(!!s.seen[id], i, s.sr); }));

    return {
      t, p, rv, ph: phv, note: t.kbdNote + ' ' + t.demoNote, spring: SPRING, stackTxt: '0\n1\n2\n3\n4\n5\n6\n7\n8\n9\n*', rollMs: rm ? 0 : 700, cardMs: rm ? 0 : 450,
      isTr: s.lang === 'tr', isEn: s.lang === 'en', langX: s.lang === 'tr' ? '0px' : '44px',
      setTr: () => this.setLang('tr'), setEn: () => this.setLang('en'),
      // hero art
      zA: aFront ? 3 : 1, zB: aFront ? 1 : 3,
      tfA: aFront ? 'rotate(-3deg) translate(8px,-8px)' : 'rotate(-9deg)', tfB: aFront ? 'rotate(7deg)' : 'rotate(1deg) translate(-8px,-12px)',
      swapCards: () => this.setState({ front: aFront ? 1 : 0 }), ringOff: s.introOn ? 163.4 * (1 - 0.903) : 163.4,
      // window
      winKey: this.winKey, stopAuto: this.stopAuto, openQa: this.openQa, openPal: this.openPal, closeAll: this.closeAll,
      chips: SAMPLES.map((label) => ({ label, run: () => { this.auto = false; this.demo(label, false); } })),
      hasEntries: s.entries.length > 0, reset: () => this.setState({ entries: [], toast: null }),
      hidden: hid, toggleHidden: () => this.setState({ hidden: !hid }), eyeOpen: hid ? 0 : 1, eyeShut: hid ? 1 : 0,
      dark: s.dark, toggleDark: () => this.setState({ dark: !s.dark }),
      leftDigits: this.digits(left, 160 + 4 * 70, s.introOn, hid, s.introDone), acctDigits: this.digits(acct, 160 + 5 * 70, s.introOn, hid, s.introDone),
      inc: m(48500), outc: m(28343 + sum), vs: hid ? '' : 'Ekim’in 25’ine göre −' + money(1453 + sum),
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
      toastText: s.toast ? s.toast.text : '', toastH: s.toast ? 60 : 0, toastOp: s.toast ? 1 : 0, undo: this.undo,
      // month strip
      stripH: s.strip.on ? 52 : 0, stripOp: s.strip.on ? 1 : 0, stripBars,
      stripDay: sd ? sd + ' ' + t.mo + (sd > 24 ? ' · ' + t.est : '') : '', stripEst: sd > 24 ? '~' : '',
      stripDigits: this.digits(bal(sd || 1), 0, true, false, true), scrubMs: rm ? 0 : 180,
      // taksit
      tkBuy: tk.buy, tkCut: tk.cut, tkBuyText: tk.buy + ' ' + t.mo, tkCutText: t.tkDay(tk.cut), onBuy: this.onBuy, onCut: this.onCut, tkCounts, tkPillX: ([1, 3, 6].indexOf(tk.n) * 48) + 'px', tkCols,
      tkNote1: tk.n > 1 ? t.tkFirst(firstMon) : t.tkSingle(firstMon), tkNote2: tk.n > 1 ? t.tkBudget(firstMon) : t.tkBudget1,
      // features
      segsI, instText: s.paid >= 6 ? '6/6 · bitti' : s.paid + '/6 · kalan ' + (6 - s.paid) + ' taksit, ' + money((6 - s.paid) * 2000),
      instBtn: s.paid >= 6 ? t.again : t.pay, payInst: () => this.setState({ paid: s.paid >= 6 ? 1 : s.paid + 1 }),
      recH: s.confirmed ? 0 : 70, recOp: s.confirmed ? 0 : 1, rtH: s.confirmed ? 56 : 0, rtOp: s.confirmed ? 1 : 0,
      confirmRec: () => this.setState({ confirmed: true }), undoRec: () => this.setState({ confirmed: false }),
      meters, debts,
      // phone
      phDigits: this.digits(pLeft, 160 + 3 * 70, pOn, false, s.introDone && !!ph.added), phBars, phRings,
      phAcct: money(77470 - ph.added), phBar: pOn ? 0.97 : 0,
      phRecH: ph.confirmed ? 0 : 66, phRecOp: ph.confirmed ? 0 : 1, phDoneH: ph.confirmed ? 24 : 0, phDoneOp: ph.confirmed ? 1 : 0,
      phOpen: () => this.setPh({ sheet: true }), phClose: () => this.setPh({ sheet: false }), phConfirm: () => this.setPh({ confirmed: true }),
      phScrimOp: ph.sheet ? 1 : 0, phScrimPe: ph.sheet ? 'auto' : 'none', phSheetY: ph.sheet ? '0%' : '105%', phSheetMs: rm ? 0 : 380,
      sheetDigits: this.digits(ph.amt, 0, true, false, true), amtChips, catChips, phSave: this.phSave, phReplay: this.phReplay,
      // log
      logH: s.logOpen ? 190 : 0, logOp: s.logOpen ? 1 : 0, logOpen: s.logOpen, toggleLog: () => this.setState({ logOpen: !s.logOpen }), logBtn: s.logOpen ? t.less : t.more
    };
  }
}
