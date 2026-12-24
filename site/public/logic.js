// Pure parts of the page: figures, the quick-add reader, the installment plan.
// The app's motion values (docs/design/motion.md): the ui and travel curves and the intro spring.
export const SPRING = (() => {
  const f = (t) => 1 - Math.exp(-6.5 * t) * (Math.cos(9.86 * t) + 0.659 * Math.sin(9.86 * t));
  const end = f(1), pts = [];
  for (let i = 0; i <= 36; i++) pts.push((f(i / 36) / end).toFixed(3));
  return 'linear(' + pts.join(',') + ')';
})();
export const LIGHT = { bg: '#FCFCFD', card: '#FFFFFF', surface: '#F3F4F6', tray: '#F3F4F6', inner: '#FFFFFF', line: '#E4E5E9', text: '#16171B', muted: '#62656D', ink2: '#3E4048', faint: '#D3D6DE', disabled: '#B4B7BF', accent: '#2D5BE3', onAccent: '#FFFFFF', accentSoft: '#E9EEFC', income: '#0F7A47', incomeSoft: '#E8F6EE', danger: '#E5484D', dangerInk: '#B4262C', dangerSoft: '#FDECEC', warnInk: '#865600', warnSoft: '#FFF3D6', thumb: '#FFFFFF', tileLine: 'transparent', track: '#E4E5E9', bar: '#D3D6DE', rowHi: '#F3F4F6', shadow: '0 1px 2px rgba(22,23,27,0.05), 0 4px 14px -8px rgba(22,23,27,0.10)' };
export const DARK = { bg: '#0E0F12', card: '#17181C', surface: '#222429', tray: '#141519', inner: '#1E2025', line: '#2A2C33', text: '#EDEEF1', muted: '#9A9DA6', ink2: '#C9CBD2', faint: '#3C3F47', disabled: '#55585F', accent: '#7D9BFF', onAccent: '#0E0F12', accentSoft: '#1E2644', income: '#3DD68C', incomeSoft: '#12291E', danger: '#FF6B6F', dangerInk: '#FF8A8D', dangerSoft: '#34191C', warnInk: '#FFC95C', warnSoft: '#33260A', thumb: '#35373F', tileLine: '#24262C', track: '#2A2C33', bar: '#3C3F47', rowHi: '#222429', shadow: 'none' };
export const BASE = [54, 30, 15, 2, 29, 18, 2, 8, 25, 2, 20, 2, 17, 2, 35, 2, 38, 2, 2, 42, 2, 23, 2, 31, 6, 2, 2, 2, 2, 2];
export const TODAY = 23;
export const BUDGETS = [{ name: 'Yemek', spent: 1665, limit: 1500 }, { name: 'Market', spent: 5420, limit: 6000 }, { name: 'Ulaşım', spent: 1180, limit: 2500 }];
export const CATS = [
  [/^(market|groceries|grocery|supermarket)$/, 'Market'],
  [/^(kahve|yemek|restoran|burger|döner|doner|pizza|coffee|lunch|dinner|restaurant|food)$/, 'Yemek'],
  [/^(benzin|taksi|otobüs|otobus|metro|akaryakıt|fuel|petrol|gas|taxi|bus|train)$/, 'Ulaşım'],
  [/^(abonelik|subscription)$/, 'Abonelik']
];
export const PAYEES = [
  { name: 'Maaş hesabı', words: [['maaş', 'hesabı'], ['salary', 'account']], card: false },
  { name: 'Kart 1', words: [['kart', '1'], ['card', '1']], card: true },
  { name: 'Kart 2', words: [['kart', '2'], ['card', '2']], card: true },
  { name: 'Nakit', words: [['nakit'], ['cash']], card: false }
];
export const CASH = PAYEES[3];
export const fmt = (n) => String(Math.abs(Math.round(n))).replace(/\B(?=(\d{3})+(?!\d))/g, '.');
export const money = (n) => (n < 0 ? '−' : '') + '₺' + fmt(n);
export const SECTION_ORDER = { why: ['whyA', 'whyB'], how: ['how0', 'how1', 'how2', 'how3'], tak: ['tk0', 'tk1'], more: ['m0', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6'], phone: ['phA', 'phB'], log: ['log0', 'log1', 'log2'], end: ['end0', 'end1'] };
export const SAMPLES = { tr: ['450 market', '95 kahve dün', '1200 benzin 3 taksit kart 2'], en: ['450 groceries', '95 coffee yesterday', '1200 fuel 3 installments card 2'] };

// What the quick-add dialog reads from a typed line.
export function parseQuick(text) {
  const toks = [];
  const re = /\S+/g; let m;
  while ((m = re.exec(text))) toks.push({ w: m[0], lw: m[0].toLocaleLowerCase('tr'), s: m.index, e: m.index + m[0].length, type: null });
  const mark = (a, b, type) => { for (let k = a; k <= b; k++) toks[k].type = type; };
  let inst = 1;
  for (let i = 0; i < toks.length - 1; i++) {
    if (/^\d+$/.test(toks[i].lw) && /^(taksit(li|le)?|install?ments?)$/.test(toks[i + 1].lw)) { inst = +toks[i].lw; mark(i, i + 1, 'inst'); break; }
  }
  let payee = null;
  const variants = PAYEES.flatMap((p) => p.words.map((w) => ({ p, w }))).sort((a, b) => b.w.length - a.w.length);
  for (const { p, w } of variants) {
    for (let i = 0; i + w.length <= toks.length && !payee; i++) {
      if (w.every((x, k) => !toks[i + k].type && toks[i + k].lw === x)) { payee = p; mark(i, i + w.length - 1, 'pay'); }
    }
    if (payee) break;
  }
  let day = 'bugün';
  const di = toks.findIndex((t) => !t.type && ['dün', 'bugün', 'yesterday', 'today'].includes(t.lw));
  if (di >= 0) { day = toks[di].lw === 'dün' || toks[di].lw === 'yesterday' ? 'dün' : 'bugün'; mark(di, di, 'day'); }
  let amount = 0;
  const ai = toks.findIndex((t) => !t.type && /^(\d{1,3}(\.\d{3})+|\d+)(,\d{1,2})?$/.test(t.w));
  if (ai >= 0) { amount = Math.round(parseFloat(toks[ai].w.replace(/\./g, '').replace(',', '.'))); mark(ai, ai, 'amt'); }
  let cat = 'Diğer', explicitCat = false;
  const ci = toks.findIndex((t) => !t.type && CATS.some((c) => c[0].test(t.lw)));
  if (ci >= 0) { cat = CATS.find((c) => c[0].test(toks[ci].lw))[1]; explicitCat = true; toks[ci].type = 'cat'; }
  const note = toks.filter((t) => !t.type || t.type === 'cat').map((t) => t.w).join(' ');
  const problem = inst > 1 && !(payee && payee.card) ? 'card' : amount > 99999 ? 'big' : '';
  // pieces for the highlight layer
  const segs = [];
  let cur = 0, k = 0;
  while (k < toks.length) {
    let t = toks[k], end = t.e, j = k;
    if (t.type) while (j + 1 < toks.length && toks[j + 1].type === t.type && (t.type === 'inst' || t.type === 'pay')) { j++; end = toks[j].e; }
    if (t.s > cur) segs.push({ text: text.slice(cur, t.s), type: null });
    segs.push({ text: text.slice(t.s, end), type: t.type });
    cur = end; k = j + 1;
  }
  if (cur < text.length) segs.push({ text: text.slice(cur), type: null });
  return { amount, cat, explicitCat, payee, day, inst, note, problem, segs, hasPayee: !!payee, hasDay: di >= 0 };
}

// Which of seven months, from November 2026, carry a part of an installment purchase.
// The first part is the first statement cut on or after the day of the purchase;
// each later one is a month on, and a short month moves its cut to its last day
// (installmentCuts in lib/domain/installments.dart).
export function taksitPlan(buy, cut, count) {
  const firstOffset = buy <= Math.min(cut, 30) ? 0 : 1;
  const months = [0, 1, 2, 3, 4, 5, 6].map((j) => {
    const idx = 10 + j, month = idx % 12, year = 2026 + Math.floor(idx / 12);
    const days = new Date(year, month + 1, 0).getDate();
    const k = j - firstOffset;
    return { month, days, cutDay: Math.min(cut, days), part: k >= 0 && k < count ? k : -1 };
  });
  return { firstOffset, firstMonth: (10 + firstOffset) % 12, months };
}

// Release notes (public/releases.js, built from the changelog).
const MONTHS = {
  tr: ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'],
  en: ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
};

/** "18 Aralık 2026" or "December 18, 2026" from "2026-12-18". */
export function releaseDate(iso, lang) {
  const [y, m, d] = iso.split('-').map(Number);
  const month = MONTHS[lang][m - 1];
  return lang === 'tr' ? `${d} ${month} ${y}` : `${month} ${d}, ${y}`;
}

/** A release's short lines in the page language. */
export const releaseItems = (r, lang) => r[lang];

/** The Birikim card's two goals (the prototype's figures). */
export const SAVINGS = [
  { key: 'goalTrip', saved: 12000, target: 30000 },
  { key: 'goalWasher', saved: 6000, target: 18999 },
];

// What the theme button leaves in localStorage. Null takes the choice out: the page follows the device again.
export const themeToSave = (dark, deviceDark) => (dark === deviceDark ? null : dark ? 'dark' : 'light');

// Whether the header floats, given where the page is and whether it floats now.
export const detached = (y, floating) => y > (floating ? 8 : 24);
