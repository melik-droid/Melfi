// The web app's Özet screen, as lib/features/home draws it at 1120 px wide.
import { html, icon, keycap, figure } from './ui.js';
import { cardFace } from './ui.js';

const W = 1120;

const MARK = html`<svg width="30" height="30" viewBox="7.5 8 241 241" aria-hidden="true"><path fill="#2D5BE3" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>`;

const label = (p, text) => html`<div style=${`font-size: 13px; color: ${p.muted}`}>${text}</div>`;

const link = (p, text, onClick) => html`<button type="button" class="press" onClick=${onClick} style=${`border: 0; background: transparent; padding: 6px 0; font: 600 13px Geist, Inter, sans-serif; color: ${p.accent}; cursor: pointer`}>${text}</button>`;

const NAV = [['house', 'Özet'], ['arrow-left-right', 'Hareketler'], ['wallet', 'Cüzdan'], ['chart-pie', 'Bütçe'], ['repeat', 'Tekrarlayanlar'], ['sliders-horizontal', 'Ayarlar']];

const sidebar = (V, p) => html`<div class="wide" style=${`width: 220px; flex: none; box-sizing: border-box; background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 22px; padding: 18px 12px 14px; display: flex; flex-direction: column; transition: background 300ms`}>
  <div style="display: flex; align-items: center; gap: 8px; padding: 0 12px 14px">${MARK}<span style=${`font-size: 27px; font-weight: 600; letter-spacing: -0.04em; color: ${p.text}`}>melfi</span></div>
  ${NAV.map(([ic, name], i) => html`<div style=${`display: flex; align-items: center; gap: 12px; height: 44px; box-sizing: border-box; padding: 0 12px; margin-bottom: 2px; border-radius: 12px; font-size: 15px; font-weight: ${i === 0 ? 500 : 500}; color: ${i === 0 ? p.accent : p.text}; background: ${i === 0 ? p.inner : 'transparent'}; box-shadow: ${i === 0 ? p.shadow : 'none'}`}>${icon(ic, 20)}<span style="flex: 1">${name}</span>${name === 'Cüzdan' ? html`<span style=${`width: 8px; height: 8px; border-radius: 4px; background: ${p.danger}`}></span>` : null}</div>`)}
  <div style="flex: 1"></div>
  <div style=${`display: flex; align-items: center; gap: 12px; height: 44px; padding: 0 12px; font-size: 15px; font-weight: 500; color: ${p.text}`}>${icon('keyboard', 20)}<span>Kısayollar</span></div>
</div>`;

const squareButton = (p, content, label, onClick, disabled) => html`<button type="button" class="press" aria-label=${label} onClick=${onClick} style=${`width: 44px; height: 44px; flex: none; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 12px; color: ${disabled ? p.disabled : p.text}; display: flex; align-items: center; justify-content: center; cursor: pointer; transition: background 300ms`}>${content}</button>`;

const topBar = (V, p) => html`<div style="display: flex; align-items: center; gap: 8px; height: 44px; margin: 4px 0 16px">
  <span style=${`font-size: 24px; font-weight: 600; letter-spacing: -0.02em; margin-right: 8px; color: ${p.text}`}>Özet</span>
  <span style=${`width: 34px; height: 34px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 12px; display: flex; align-items: center; justify-content: center; color: ${p.text}`}>${icon('chevron-left', 18)}</span>
  <span style=${`height: 34px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 12px; display: flex; align-items: center; gap: 6px; padding: 0 12px; font-size: 14px; font-weight: 500; color: ${p.text}`}>Kasım 2026 ${icon('chevron-down', 16)}</span>
  <span style=${`width: 34px; height: 34px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 12px; display: flex; align-items: center; justify-content: center; color: ${p.disabled}`}>${icon('chevron-right', 18)}</span>
  <div style="flex: 1"></div>
  <button type="button" class="press" onClick=${V.openPal} aria-label="Komut ara" style=${`width: 280px; height: 44px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 12px; display: flex; align-items: center; gap: 8px; padding: 0 12px; cursor: pointer; font: 400 14px Geist, Inter, sans-serif; color: ${p.muted}; transition: background 300ms`}>${icon('search', 16, p.muted)}<span style="flex: 1; text-align: left">Komut ara</span>${keycap(p, '⌘')}${keycap(p, 'K')}</button>
  ${squareButton(p, html`<span style="display: flex; position: relative; width: 20px; height: 20px">${icon('eye', 20)}<span style=${`position: absolute; left: 1px; top: 9px; width: 19px; height: 2px; background: ${p.text}; border-radius: 1px; transform-origin: left center; transform: rotate(45deg) scaleX(${V.hid ? 1 : 0}); transition: transform 250ms cubic-bezier(.3,.75,.1,1)`}></span></span>`, 'Tutarları gizle / göster', V.toggleHidden)}
  <button type="button" class="press" onClick=${V.openQa} style=${`height: 44px; border: 0; background: ${p.accent}; color: ${p.onAccent}; border-radius: 12px; padding: 0 14px; display: flex; align-items: center; gap: 8px; font: 600 14px Geist, Inter, sans-serif; cursor: pointer; transition: background 300ms`}>${icon('plus', 18)}<span>Gider ekle</span>${keycap(p, 'N', true)}</button>
</div>`;

const delta = (p, ink, text) => html`<span style=${`color: ${ink}`}>${text}</span>`;

const monthTile = (V, p) => html`<div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 10px; transition: background 300ms; ${V.rv.tA}`}>
  <div style="display: flex; justify-content: space-between; align-items: center; gap: 8px">${label(p, 'Bu ay kalan')}<span style=${`background: ${p.dangerSoft}; color: ${p.dangerInk}; border-radius: 12px; padding: 4px 10px; font-size: 12px; font-weight: 500; white-space: nowrap`}>${V.vs}</span></div>
  <div style=${`color: ${p.text}`}>${figure(V, V.leftDigits, 44)}</div>
  <div style=${`display: flex; gap: 16px; flex-wrap: wrap; font-size: 13px; color: ${p.muted}`}>
    <span style="display: flex; align-items: center; gap: 6px"><span style=${`width: 8px; height: 8px; border-radius: 2px; background: ${p.income}`}></span>Gelen <b style=${`font-weight: 600; color: ${p.text}`}>${V.inc}</b> ${delta(p, p.income, V.gelenDelta)}</span>
    <span style="display: flex; align-items: center; gap: 6px"><span style=${`width: 8px; height: 8px; border-radius: 2px; background: ${p.text}`}></span>Giden <b style=${`font-weight: 600; color: ${p.text}`}>${V.outc}</b> ${delta(p, p.dangerInk, V.gidenDelta)}</span>
  </div>
  <div style="display: flex; justify-content: space-between; align-items: center; gap: 12px; padding-top: 6px">
    ${label(p, 'Günlük harcama')}
    <div role="group" aria-label="Grafik türü" style=${`position: relative; display: flex; background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 12px; padding: 3px; transition: background 300ms`}>
      <div style=${`position: absolute; top: 3px; left: 3px; width: 86px; height: 36px; border-radius: 9px; background: ${p.thumb}; box-shadow: ${p.shadow}; transform: translateX(${V.modeX}); transition: transform 300ms cubic-bezier(.32,.72,0,1), background 300ms`}></div>
      <button type="button" class="press" onClick=${V.setDaily} aria-pressed=${V.isDaily} style=${`position: relative; width: 86px; height: 36px; border: 0; background: transparent; font: 600 13px Geist, Inter, sans-serif; color: ${V.isDaily ? p.text : p.muted}; cursor: pointer`}>Günlük</button>
      <button type="button" class="press" onClick=${V.setCum} aria-pressed=${V.isCum} style=${`position: relative; width: 86px; height: 36px; border: 0; background: transparent; font: 600 13px Geist, Inter, sans-serif; color: ${V.isCum ? p.text : p.muted}; cursor: pointer`}>Birikimli</button>
    </div>
  </div>
  <div style=${`display: flex; align-items: flex-end; gap: 4px; height: 58px; border-bottom: 1px solid ${p.line}`}>
    ${V.bars.map((b) => html`<div style=${`flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 3px 3px 0 0; transition: height 800ms ${V.spring} ${b.delay}ms, background 300ms`}></div>`)}
  </div>
  <div style=${`font-size: 12px; color: ${p.muted}`}>Geçen ayın aynı gününe kıyaslanır, ayın tamamıyla değil.</div>
</div>`;

const budgetTile = (V, p) => html`<div style=${`flex: 1 1 0; min-width: 0; background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 20px; padding: 18px; display: flex; flex-direction: column; gap: 14px; transition: background 300ms; ${V.rv.tB}`}>
  ${label(p, 'Bütçe')}
  <div style="display: flex; justify-content: space-between; gap: 4px">
    ${V.rings.map((r) => html`<div style="flex: 1; min-width: 0; text-align: center; font-size: 12px; color: ${p.muted}">
      <svg width="68" height="68" viewBox="0 0 64 64" style="display: block; margin: 0 auto 6px; transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" stroke=${p.track} stroke-width="5.5" style="transition: stroke 300ms"/><circle cx="32" cy="32" r="26" fill="none" stroke=${r.color} stroke-width="5.5" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${r.off} style=${`transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) ${r.delay}ms, stroke 300ms`}/></svg>
      <div style=${`color: ${p.muted}`}>${r.name}</div><div style=${`color: ${r.ink}; font-weight: 500`}>${r.label}</div>
    </div>`)}
  </div>
  <div style=${`font-size: 12px; color: ${p.dangerInk}; min-height: 16px`}>${V.overNote}</div>
</div>`;

const todayRow = (V, p, e) => html`<div style=${`overflow: hidden; max-height: ${e.maxH}px; opacity: ${e.op}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms`}>
  <div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 16px; padding: 10px 14px; margin-bottom: 8px; display: flex; align-items: center; gap: 12px; transition: background 300ms`}>
    <span style=${`width: 36px; height: 36px; border-radius: 12px; background: ${p.tray}; color: ${p.ink2}; display: flex; align-items: center; justify-content: center; flex: none`}>${icon(e.icon, 18)}</span>
    <span style="flex: 1; min-width: 0; font-size: 15px; font-weight: 500; overflow: hidden">${e.name}<br/><span style=${`display: block; font-size: 12px; font-weight: 400; color: ${p.muted}; white-space: nowrap; overflow: hidden; text-overflow: ellipsis`}>${e.sub}</span></span>
    <b style="font-size: 17px; font-weight: 600; white-space: nowrap">${e.amount}</b>
  </div>
</div>`;

const todayTile = (V, p) => html`<div style=${`flex: 1 1 0; min-width: 0; background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 20px; padding: 18px; transition: background 300ms; ${V.rv.tC}`}>
  <div style="display: flex; justify-content: space-between; align-items: center; padding-bottom: 10px">${label(p, 'Bugün')}${link(p, 'Tümü', V.stub)}</div>
  ${V.rows.map((e) => todayRow(V, p, e))}
</div>`;

const whereTile = (V, p) => html`<div style=${`background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 22px; padding: 18px; transition: background 300ms; ${V.rv.tC}`}>
  <div style="display: flex; justify-content: space-between; align-items: center; padding-bottom: 12px">${label(p, 'Nereye gitti')}${link(p, 'Ay özeti', V.stub)}</div>
  <div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 16px; padding: 14px 16px; display: grid; grid-template-columns: 1fr 1fr; grid-auto-flow: column; grid-template-rows: repeat(5, auto); column-gap: 24px; row-gap: 10px; transition: background 300ms`}>
    ${V.catRows.map((c) => html`<div style="min-width: 0">
      <div style="display: flex; align-items: center; gap: 8px; font-size: 13px"><span style=${`width: 8px; height: 8px; border-radius: 2px; background: ${p.ink2}; flex: none`}></span><span style="flex: 1; min-width: 0">${c.name}</span><span style=${`font-weight: 500; color: ${p.text}`}>${c.amount}</span></div>
      <div style=${`margin: 6px 0 0 16px; height: 4px; border-radius: 2px; background: ${p.track}; overflow: hidden; transition: background 300ms`}><div style=${`height: 4px; border-radius: 2px; background: ${p.ink2}; transform-origin: left; transform: scaleX(${c.frac}); transition: transform 700ms cubic-bezier(.45,0,.1,1)`}></div></div>
    </div>`)}
  </div>
</div>`;

const accountsTile = (V, p) => html`<div style=${`background: ${p.tray}; border: 1px solid ${p.tileLine}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 10px; transition: background 300ms; ${V.rv.tD}`}>
  ${label(p, 'Hesaplarda')}
  <div style=${`color: ${p.text}`}>${figure(V, V.acctDigits, 28)}</div>
  <div style=${`height: 8px; background: ${p.track}; border-radius: 4px; overflow: hidden; transition: background 300ms`}><div style=${`height: 8px; background: ${p.accent}; border-radius: 4px; transform-origin: left; transform: scaleX(${V.acctBar}); transition: transform 700ms cubic-bezier(.45,0,.1,1) 500ms, background 300ms`}></div></div>
  <div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 14px; padding: 12px; display: grid; grid-template-columns: 1fr 1fr; row-gap: 10px; font-size: 13px; transition: background 300ms`}>
    <span style=${`color: ${p.muted}`}>Maaş hesabı</span><b style="font-weight: 500">${V.maas}</b>
    <span style=${`color: ${p.muted}`}>Nakit</span><b style="font-weight: 500">${V.nakit}</b>
  </div>
</div>`;

const alertRow = (p, bg, title, sub, action, onClick) => html`<div style=${`background: ${bg}; border-radius: 14px; padding: 12px 14px; display: flex; align-items: center; gap: 10px; transition: background 300ms`}>
  <span style="flex: 1; min-width: 0; font-size: 14px; font-weight: 600; line-height: 1.35">${title}<br/><span style=${`font-size: 12px; font-weight: 400; color: ${p.muted}`}>${sub}</span></span>
  <button type="button" class="press" onClick=${onClick} style=${`border: 0; background: transparent; color: ${p.accent}; font: 600 13px Geist, Inter, sans-serif; cursor: pointer; padding: 8px 0; flex: none`}>${action}</button>
</div>`;

const cardsTile = (V, p) => html`<div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 12px; transition: background 300ms; ${V.rv.tD}`}>
  <div style="display: flex; justify-content: space-between; align-items: center">${label(p, 'Kartlar')}${link(p, V.hid ? 'Borç ₺***' : 'Borç ₺30.303', V.stub)}</div>
  <div style="position: relative; padding-top: 12px">
    <div style="position: absolute; left: 0; right: 0; top: 0; height: 40px; border-radius: 18px; background: linear-gradient(to bottom right, #2A6355, #163D34); border: 1px solid #2A5A4E" aria-hidden="true"></div>
    <div style="position: relative">${cardFace({ skin: 'black', art: 0, name: 'Demo Kart', bank: 'Demo Banka', chip: '5 gün', debt: V.hid ? '₺***' : '₺22.833', last4: '4821', due: 'Son ödeme 30 Kas', left: V.hid ? 'Kalan ₺***' : 'Kalan ₺17.167' }, 264, p)}</div>
  </div>
  <div style=${`height: 6px; border-radius: 3px; background: ${p.track}; overflow: hidden`}><div style=${`height: 6px; width: 57%; background: ${p.accent}; border-radius: 3px`}></div></div>
  <div style=${`font-size: 12px; color: ${p.muted}; margin-top: -6px`}>Limitin %57’si</div>
  <div style="display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; font-size: 12px">
    <div style=${`color: ${p.muted}`}>Hesap kesim<div style=${`font-size: 14px; font-weight: 600; color: ${p.text}; margin-top: 3px`}>20 Ara</div></div>
    <div style=${`color: ${p.muted}`}>Ekstre<div style=${`font-size: 14px; font-weight: 600; color: ${p.text}; margin-top: 3px`}>—</div></div>
    <div style=${`color: ${p.muted}`}>Son ödeme<div style=${`font-size: 14px; font-weight: 600; color: ${p.text}; margin-top: 3px`}>30 Kas</div></div>
  </div>
  ${alertRow(p, p.dangerSoft, 'Seyahat son ödemesi geçti', V.hid ? '12 Kas · borç ₺***' : '12 Kas · borç ₺7.470', 'Öde', V.stub)}
  ${alertRow(p, p.warnSoft, 'Demo Kart ekstresi kesildi', '20 Kas kesimi · son ödeme 30 Kas', 'Ekstreyi gir', V.stub)}
</div>`;

const onayTile = (V, p) => html`<div style=${`overflow: hidden; max-height: ${V.onayH}px; opacity: ${V.onayOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out`}>
  <div style=${`background: ${p.accentSoft}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 10px; transition: background 300ms`}>
    ${label(p, 'Onay bekleyenler')}
    <div style="display: flex; align-items: center; gap: 10px">
      <span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 600; line-height: 1.3; overflow: hidden">Elektrik<br/><span style=${`display: block; font-size: 12px; font-weight: 400; color: ${p.muted}; white-space: nowrap; overflow: hidden; text-overflow: ellipsis`}>25 Kas · Onay bekliyor</span></span>
      <b style="font-size: 16px; font-weight: 600">${V.hid ? '₺***' : '₺910'}</b>
      <button type="button" class="press" onClick=${V.confirmOnay} style=${`height: 40px; border: 0; border-radius: 12px; padding: 0 18px; background: ${p.inner}; color: ${p.accent}; font: 600 14px Geist, Inter, sans-serif; cursor: pointer; transition: background 300ms`}>Onayla</button>
    </div>
  </div>
</div>`;

const nextTile = (V, p) => html`<div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 12px; transition: background 300ms`}>
  ${label(p, 'Sıradaki')}
  ${[['Kira', '1 Ara', '₺15.000', 1], ['Müzik', '8 Ara', '₺99', 1], ['Elektrik', '25 Ara', '₺910', V.onayDone ? 0 : 1]].map(([n, d, a, on]) => html`<div style=${`overflow: hidden; max-height: ${on ? 60 : 0}px; opacity: ${on}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out`}><div style="display: flex; justify-content: space-between; align-items: center; font-size: 15px; font-weight: 500">${n}<b style="font-size: 16px; font-weight: 600">${V.hid ? '−₺***' : '−' + a}</b></div><div style=${`font-size: 12px; color: ${p.muted}`}>${d}</div></div>`)}
</div>`;

const quickDialog = (V, p) => html`<div role="dialog" aria-label="Gider ekle" style=${`position: absolute; left: 0; right: 0; margin: 0 auto; top: 96px; z-index: 9; width: 580px; box-sizing: border-box; background: ${p.card}; color: ${p.text}; border: 1px solid ${p.line}; border-radius: 16px; box-shadow: 0 30px 60px -20px rgba(0,0,0,0.5); padding: 16px 20px; opacity: ${V.qaOp}; transform: ${V.qaTf}; visibility: ${V.qaVis}; pointer-events: ${V.qaPe}; transition: opacity ${V.panMs}ms ease-out, transform ${V.panMs}ms cubic-bezier(.3,.75,.1,1), visibility 0s linear ${V.qaVd}ms, background 300ms`}>
  <div style=${`font-size: 12px; color: ${p.muted}; padding-bottom: 6px`}>Gider ekle</div>
  <form onSubmit=${V.submit} style="margin: 0">
    <div style="position: relative; height: 34px">
      <div aria-hidden="true" style="position: absolute; inset: 0; white-space: pre; font: 400 20px/34px Geist, Inter, sans-serif; overflow: hidden; pointer-events: none">
        ${V.segs.map((sg) => html`<span style=${`background: ${sg.bg}; color: ${sg.ink}; box-shadow: 0 0 0 2px ${sg.bg}; border-radius: 4px`}>${sg.text}</span>`)}
      </div>
      <input id="qa-input" class="qa" type="text" value=${V.qaText} onInput=${V.onQa} onKeyDown=${V.qaKey} placeholder="örn. 450 migros maximum 3 taksit dün" autoComplete="off" aria-label="Gider" style=${`position: absolute; inset: 0; width: 100%; box-sizing: border-box; border: 0; outline: 0; padding: 0; background: transparent; font: 400 20px/34px Geist, Inter, sans-serif; color: transparent; caret-color: ${p.text}`}/>
    </div>
    <div style="display: flex; gap: 6px; flex-wrap: wrap; margin-top: 10px; min-height: 28px">
      ${V.qaChips.map((c) => html`<span style=${`background: ${c.bg}; color: ${c.ink}; border-radius: 8px; padding: 4px 8px; font-size: 12px; transition: background 250ms, color 250ms`}>${c.label}</span>`)}
    </div>
    <div style=${`display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-top: 12px; padding-top: 8px; border-top: 1px solid ${p.line}`}>
      <span style=${`flex: 1; font-size: 12px; color: ${p.muted}`}>Enter ile ekle · Esc kapat</span>
      <button type="button" class="press" onClick=${V.detailed} style=${`border: 0; background: transparent; color: ${p.accent}; border-radius: 14px; padding: 0 16px; height: 46px; font: 500 15px Geist, Inter, sans-serif; cursor: pointer`}>Ayrıntılı</button>
      <button type="submit" class="press" style=${`border: 0; border-radius: 14px; padding: 0 20px; height: 46px; font: 600 15px Geist, Inter, sans-serif; cursor: pointer; background: ${V.addBg}; color: ${V.addInk}; transition: background 250ms, color 250ms`}>Ekle</button>
    </div>
  </form>
</div>`;

const paletteDialog = (V, p) => html`<div role="dialog" aria-label="Komut paleti" style=${`position: absolute; left: 0; right: 0; margin: 0 auto; top: 96px; z-index: 9; width: 580px; box-sizing: border-box; background: ${p.card}; color: ${p.text}; border: 1px solid ${p.line}; border-radius: 16px; box-shadow: 0 30px 60px -20px rgba(0,0,0,0.5); opacity: ${V.palOp}; transform: ${V.palTf}; visibility: ${V.palVis}; pointer-events: ${V.palPe}; transition: opacity ${V.panMs}ms ease-out, transform ${V.panMs}ms cubic-bezier(.3,.75,.1,1), visibility 0s linear ${V.palVd}ms, background 300ms`}>
  <input id="pal-input" class="qa" type="text" value=${V.palText} onInput=${V.onPal} onKeyDown=${V.palKey} placeholder="Komut ara" autoComplete="off" aria-label="Komut ara" style=${`width: 100%; box-sizing: border-box; height: 48px; border: 0; outline: 0; background: transparent; padding: 0 16px; font: 400 16px Geist, Inter, sans-serif; color: ${p.text}; border-bottom: 1px solid ${p.line}`}/>
  <div style="padding: 8px; display: flex; flex-direction: column">
    <div style=${`padding: 4px 8px; font-size: 12px; color: ${p.muted}`}>Git ve yap</div>
    ${V.cmds.map((c) => html`<button type="button" onClick=${c.run} style=${`display: flex; justify-content: space-between; align-items: center; width: 100%; border: 0; background: ${c.bg}; color: ${p.text}; border-radius: 12px; padding: 0 10px; min-height: 44px; cursor: pointer; font: 400 14px Geist, Inter, sans-serif; text-align: left; transition: background 150ms`}><span>${c.label}</span>${c.key ? keycap(p, c.key) : null}</button>`)}
  </div>
</div>`;

/** The window with its Dene: row and note, as one section. */
export const demoSection = (V) => {
  const p = V.p;
  const s = V.winScale, H = Math.round(V.winVisible / s);
  return html`<section aria-label="Melfi" class="demo screen" style="position: relative; width: 100%; max-width: 1168px; margin: 0 auto; box-sizing: border-box; padding: 0 24px">
    <div style=${`display: flex; gap: 8px; flex-wrap: wrap; align-items: center; padding: 0 4px 14px; font-size: 14px; color: #62656D; ${V.rv.chips}`}>
      <span style="margin-right: 4px">${V.t.tryIt}</span>
      ${V.chips.map((c) => html`<button class="press" onClick=${c.run} style="border: 1px solid #E4E5E9; background: #fff; border-radius: 10px; padding: 8px 12px; font: 500 13px 'Geist Mono', monospace; color: #16171B; cursor: pointer; min-height: 36px">${c.label}</button>`)}
      <button class="press" onClick=${V.toggleDark} aria-pressed=${V.dark} style=${`border: 1px solid ${V.dark ? '#16171B' : '#E4E5E9'}; background: ${V.dark ? '#16171B' : '#fff'}; border-radius: 10px; padding: 8px 12px; font: 500 13px Geist, Inter, sans-serif; color: ${V.dark ? '#fff' : '#16171B'}; cursor: pointer; min-height: 36px; transition: background 250ms, color 250ms`}>${V.t.dark}</button>
      ${V.hasEntries ? html`<button class="press" onClick=${V.reset} style="border: 0; background: transparent; color: #2D5BE3; font: 600 14px Geist, Inter, sans-serif; cursor: pointer; padding: 8px 6px; min-height: 36px">${V.t.reset}</button>` : null}
    </div>
    <div style=${`width: ${Math.round(W * s)}px; height: ${V.winVisible}px; margin: 0 auto; position: relative`}>
      <div tabIndex="0" onKeyDown=${V.winKey} onClick=${V.stopAuto} aria-label="Melfi demo penceresi" style=${`position: absolute; left: 0; top: 0; width: ${W}px; height: ${H}px; box-sizing: border-box; transform: scale(${s}); transform-origin: 0 0; background: ${p.bg}; color: ${p.text}; border: 1px solid ${p.line}; border-radius: 22px; box-shadow: 0 30px 60px -30px rgba(22,23,27,0.32); padding: 12px 24px 12px 12px; display: flex; gap: 24px; overflow: hidden; transition: background 300ms, border-color 300ms; ${V.rv.tA}`}>
        ${sidebar(V, p)}
        <div style="flex: 1; min-width: 0; display: flex; flex-direction: column">
          ${topBar(V, p)}
          <div style="display: flex; gap: 12px; align-items: flex-start">
            <div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 12px">
              ${monthTile(V, p)}
              <div style="display: flex; gap: 12px">${budgetTile(V, p)}${todayTile(V, p)}</div>
              ${whereTile(V, p)}
            </div>
            <div style="width: 300px; flex: none; display: flex; flex-direction: column; gap: 12px">
              ${accountsTile(V, p)}${cardsTile(V, p)}${onayTile(V, p)}${nextTile(V, p)}
            </div>
          </div>
        </div>
        <div aria-hidden="true" style=${`position: absolute; left: 0; right: 0; bottom: 0; height: 96px; pointer-events: none; background: linear-gradient(to bottom, transparent, ${p.bg}); transition: background 300ms`}></div>
        <div style=${`position: absolute; left: 0; right: 0; bottom: 14px; display: flex; justify-content: center; pointer-events: none; z-index: 6`}>
          <div style=${`overflow: hidden; max-height: ${V.toastH}px; opacity: ${V.toastOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms; pointer-events: auto`}>
            <div style="background: #16171B; color: #fff; border-radius: 14px; padding: 8px 8px 8px 16px; display: flex; align-items: center; gap: 14px; font-size: 14px; margin-bottom: 4px; box-shadow: 0 10px 24px rgba(0,0,0,0.25)"><span>${V.toastText}</span>${V.toastUndo ? html`<button type="button" class="press" onClick=${V.undo} style="border: 0; background: transparent; color: #7D9BFF; font: 600 13px Geist, Inter, sans-serif; cursor: pointer; padding: 8px 10px; min-height: 40px">Geri al</button>` : null}</div>
          </div>
        </div>
        <div onClick=${V.closeAll} style=${`position: absolute; inset: 0; z-index: 8; background: rgba(0,0,0,0.45); opacity: ${V.scrimOp}; pointer-events: ${V.scrimPe}; transition: opacity ${V.scrimMs}ms ease-out`}></div>
        ${quickDialog(V, p)}${paletteDialog(V, p)}
      </div>
    </div>
    <p style="margin: 14px 4px 0; font-size: 13px; color: #62656D; text-align: center">${V.note}</p>
  </section>`;
};
