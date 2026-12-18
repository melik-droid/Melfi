// The phone app's Özet screen and its add sheet, as lib/features/home and entry_sheet.dart draw them (390 px wide).
import { html, icon, figure, cardFace } from './ui.js';
import { LIGHT } from './logic.js';

// The palette of the theme being drawn; phoneFrame sets it before anything below renders.
let p = LIGHT;

const FONT = 'Geist, Inter, sans-serif';

const MARK = html`<svg width="30" height="30" viewBox="7.5 8 241 241" aria-hidden="true"><path style="fill: var(--accent)" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>`;

const lab = (text) => html`<div style=${`font-size: 13px; color: ${p.muted}`}>${text}</div>`;

const homeScreen = (V) => {
  const ph = V.phv;
  return html`<div style="padding: 14px 20px 0; display: flex; flex-direction: column; gap: 12px">
    <div style=${`display: flex; justify-content: space-between; align-items: center; height: 44px; ${ph.h}`}>
      <span style="display: flex; align-items: center; gap: 12px; font-size: 17px; font-weight: 600">${MARK}<span style="display: flex; align-items: center; gap: 4px">${V.u.monthYear} ${icon('chevron-down', 16)}</span></span>
      <span style=${`width: 44px; height: 44px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 14px; display: flex; align-items: center; justify-content: center`}>${icon('sliders-horizontal', 20)}</span>
    </div>
    <div style=${`background: ${p.card}; box-shadow: ${p.shadow}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 10px; ${ph.a}`}>
      <div style="display: flex; justify-content: space-between; align-items: center; gap: 8px"><span style=${`display: flex; align-items: center; gap: 10px; font-size: 13px; color: ${p.muted}`}>${V.u.leftMonth} ${icon('eye', 16)}</span><span style=${`background: ${p.dangerSoft}; color: ${p.dangerInk}; border-radius: 12px; padding: 4px 10px; font-size: 12px; font-weight: 500; white-space: nowrap`}>${V.u.vs('−₺1.453')}</span></div>
      <div>${figure(V, V.phDigits, 44)}</div>
      <div style=${`display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: ${p.muted}`}>
        <span style="display: flex; align-items: center; gap: 6px"><span style=${`width: 8px; height: 8px; border-radius: 2px; background: ${p.income}`}></span>${V.u.inW} <b style=${`font-weight: 600; color: ${p.text}`}>₺${V.phIn}</b> <span style=${`color: ${p.income}`}>+₺${V.phInDelta}</span></span>
        <span style="display: flex; align-items: center; gap: 6px"><span style=${`width: 8px; height: 8px; border-radius: 2px; background: ${p.text}`}></span>${V.u.outW} <b style=${`font-weight: 600; color: ${p.text}`}>₺${V.phOut}</b> <span style=${`color: ${p.dangerInk}`}>+₺${V.phOutDelta}</span></span>
      </div>
      <div style="display: flex; justify-content: space-between; align-items: center; padding-top: 4px">${lab(V.u.dailySpend)}<div style=${`position: relative; display: flex; background: ${p.tray}; border-radius: 12px; padding: 3px`}><div style=${`position: absolute; top: 3px; left: 3px; width: 86px; height: 38px; border-radius: 9px; background: ${p.thumb}; box-shadow: ${p.shadow}`}></div><span style="position: relative; width: 86px; height: 38px; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600">${V.u.daily}</span><span style=${`position: relative; width: 86px; height: 38px; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600; color: ${p.muted}`}>${V.u.cum}</span></div></div>
      <div style="display: flex; align-items: flex-end; gap: 3px; height: 56px">
        ${V.phBars.map((b) => html`<div style=${`flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 3px 3px 0 0; transition: height 800ms ${V.spring} ${b.delay}ms`}></div>`)}
      </div>
    </div>
    <div style=${`display: flex; gap: 10px; ${ph.b}`}>
      <button type="button" class="press" onClick=${V.phOpenExpense} style=${`flex: 1; height: 48px; border: 0; border-radius: 14px; background: ${p.accent}; color: ${p.onAccent}; font: 600 16px ${FONT}; cursor: pointer; display: flex; align-items: center; justify-content: center; gap: 8px`}>${icon('plus', 18)}${V.u.addExpense}</button>
      <button type="button" class="press" onClick=${V.phOpenIncome} style=${`flex: 1; height: 48px; border: 1px solid ${p.line}; border-radius: 14px; background: ${p.card}; color: ${p.text}; font: 600 16px ${FONT}; cursor: pointer; display: flex; align-items: center; justify-content: center; gap: 8px`}>${icon('arrow-down-left', 18, p.income)}${V.u.income}</button>
    </div>
    <div style=${`overflow: hidden; max-height: ${V.phOnayH}px; opacity: ${V.phOnayOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out; ${ph.c}`}>
      <div style=${`background: ${p.accentSoft}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 10px`}>
        ${lab(V.u.pending)}
        <div style="display: flex; align-items: center; gap: 10px"><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 600; line-height: 1.3">${V.d.electric}<br/><span style=${`font-size: 12px; font-weight: 400; color: ${p.muted}`}>${V.dm(25, 10)} · ${V.u.awaitingShort}</span></span><b style="font-size: 16px; font-weight: 600">₺910</b><button type="button" class="press" onClick=${V.phConfirm} style=${`height: 40px; border: 0; border-radius: 12px; padding: 0 18px; background: ${p.inner}; color: ${p.accent}; font: 600 14px ${FONT}; cursor: pointer`}>${V.u.confirm}</button></div>
      </div>
    </div>
    <div style="display: flex; gap: 12px; align-items: stretch">
      <div style=${`flex: 1; min-width: 0; background: ${p.tray}; border-radius: 20px; padding: 18px; display: flex; flex-direction: column; gap: 10px; ${ph.d}`}>
        ${lab(V.u.inAccounts)}
        <div>${figure(V, V.phAcctDigits, 28)}</div>
        <div style=${`height: 8px; background: ${p.track}; border-radius: 4px; overflow: hidden`}><div style=${`height: 8px; background: ${p.accent}; border-radius: 4px; transform-origin: left; transform: scaleX(${V.phBar}); transition: transform 700ms cubic-bezier(.45,0,.1,1) 450ms`}></div></div>
        <div style=${`background: ${p.inner}; border-radius: 14px; padding: 10px 12px; display: flex; flex-direction: column; gap: 8px; font-size: 13px`}>
          <div style="display: flex; justify-content: space-between; gap: 6px"><span style=${`color: ${p.muted}`}>${V.d.salaryShort}</span><b style="font-weight: 600">${V.phMaas}</b></div>
          <div style="display: flex; justify-content: space-between; gap: 6px"><span style=${`color: ${p.muted}`}>${V.d.cash}</span><b style="font-weight: 600">${V.phNakit}</b></div>
        </div>
      </div>
      <div style=${`flex: 1; min-width: 0; background: ${p.tray}; border-radius: 20px; padding: 18px; display: flex; flex-direction: column; gap: 10px; ${ph.e}`}>
        ${lab(V.u.budget)}
        <div style="display: flex; justify-content: space-between; gap: 2px">
          ${V.phRings.map((r) => html`<div style="text-align: center; font-size: 12px; color: ${p.muted}"><svg width="42" height="42" viewBox="0 0 64 64" style="display: block; margin: 0 auto 6px; transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" stroke=${p.track} stroke-width="8"/><circle cx="32" cy="32" r="26" fill="none" stroke=${r.color} stroke-width="8" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${r.off} style=${`transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) ${r.delay}ms`}/></svg>${r.name}</div>`)}
        </div>
        <div style=${`font-size: 12px; color: ${p.dangerInk}; text-align: center; padding-top: 6px`}>${V.phOver}</div>
      </div>
    </div>
    <div style=${`background: ${p.card}; box-shadow: ${p.shadow}; border-radius: 22px; padding: 18px; display: flex; flex-direction: column; gap: 14px; ${ph.e}`}>
      <div style="display: flex; justify-content: space-between; align-items: center">${lab(V.u.cards)}<span style=${`font-size: 13px; font-weight: 600; color: ${p.accent}`}>${V.u.debtTotal('₺30.303')}</span></div>
      <div style="display: flex; gap: 12px">
        ${[[V.d.card1, '4821', '₺22.833', 'linear-gradient(to bottom right, #2B2D34, #121317 58%, #1E2026)', '#34363E', 57], [V.d.card2, '0937', '₺7.470', 'linear-gradient(to bottom right, #2A6355, #163D34 60%, #215145)', '#2A5A4E', 30]].map(([n, l, a, bg, edge, pc]) => html`<div style=${`flex: 1; min-width: 0; height: 112px; box-sizing: border-box; border-radius: 14px; border: 1px solid ${edge}; background: ${bg}; color: #fff; padding: 12px; display: flex; flex-direction: column; justify-content: space-between`}><div style="display: flex; justify-content: space-between; font-size: 14px; font-weight: 600"><span>${n}</span><span style="font: 500 10px 'Geist Mono', monospace; opacity: 0.8">•• ${l}</span></div><div><div style="font-size: 18px; font-weight: 600; margin-bottom: 8px">${a}</div><div style="height: 3px; background: rgba(255,255,255,0.25); border-radius: 2px"><div style=${`height: 3px; width: ${pc}%; background: #fff; border-radius: 2px`}></div></div></div></div>`)}
      </div>
    </div>
  </div>`;
};

const NAVP = ['house', 'arrow-left-right', 'wallet', 'piggy-bank', 'chart-pie'];

const bottomNav = (V) => html`<div style=${`position: absolute; left: 0; right: 0; bottom: 0; height: 60px; background: ${p.bg}; border-top: 1px solid ${p.line}; display: flex; justify-content: space-around; align-items: center`}>
  ${NAVP.map((ic, i) => [ic, V.u.nav[i]]).map(([ic, name], i) => html`<button type="button" class="press" onClick=${i === 0 ? V.phReplay : null} aria-label=${name} style=${`position: relative; border: 0; background: ${i === 0 ? p.accentSoft : 'transparent'}; color: ${i === 0 ? p.accent : p.text}; border-radius: 16px; padding: 6px 14px; display: flex; flex-direction: column; align-items: center; gap: 2px; font: 500 11px ${FONT}; cursor: ${i === 0 ? 'pointer' : 'default'}`}>${icon(ic, 22)}<span>${name}</span>${i === 2 ? html`<span style=${`position: absolute; right: 22px; top: 4px; width: 7px; height: 7px; border-radius: 4px; background: ${p.danger}`}></span>` : null}</button>`)}
</div>`;

const KEYS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', ',', '0', 'del'];

const addSheet = (V) => {
  const income = V.ph.kind === 'Gelir';
  return html`<div role="dialog" aria-label=${income ? V.u.addIncome : V.u.addExpense} style=${`position: absolute; left: 0; right: 0; bottom: 0; height: 650px; box-sizing: border-box; background: ${p.bg}; border-radius: 26px 26px 0 0; padding: 8px 20px 16px; transform: translateY(${V.phSheetY}); transition: transform ${V.phSheetMs}ms cubic-bezier(.32,.72,0,1); box-shadow: 0 -10px 30px rgba(0,0,0,0.12); z-index: 5`}>
    <div style=${`width: 36px; height: 4px; border-radius: 2px; background: ${p.faint}; margin: 0 auto 12px`}></div>
    <div style="display: flex; justify-content: space-between; align-items: center">
      <div role="group" aria-label=${V.u.type} style=${`position: relative; display: flex; width: 184px; background: ${p.tray}; border-radius: 12px; padding: 3px`}>
        <div style=${`position: absolute; top: 3px; left: 3px; width: 89px; height: 38px; border-radius: 9px; background: ${p.thumb}; box-shadow: ${p.shadow}; transform: translateX(${income ? '89px' : '0px'}); transition: transform 300ms cubic-bezier(.32,.72,0,1)`}></div>
        <button type="button" class="press" onClick=${V.phKindExpense} aria-pressed=${!income} style=${`position: relative; width: 89px; height: 38px; border: 0; background: transparent; font: 600 13px ${FONT}; color: ${income ? p.muted : p.text}; cursor: pointer`}>${V.u.expense}</button>
        <button type="button" class="press" onClick=${V.phKindIncome} aria-pressed=${income} style=${`position: relative; width: 89px; height: 38px; border: 0; background: transparent; font: 600 13px ${FONT}; color: ${income ? p.text : p.muted}; cursor: pointer`}>${V.u.income}</button>
      </div>
      <button type="button" class="press" onClick=${V.phClose} aria-label=${V.u.close} style="width: 44px; height: 44px; border: 0; background: transparent; cursor: pointer; display: flex; align-items: center; justify-content: center; color: #16171B">${icon('x', 20)}</button>
    </div>
    <div style=${`display: flex; justify-content: center; align-items: center; height: 62px; font-size: 52px; font-weight: 600; letter-spacing: -0.03em; color: ${V.ph.amt ? p.text : p.disabled}`}>₺${V.ph.amt || '0'}<span aria-hidden="true" style=${`width: 2px; height: 48px; margin-left: 3px; background: ${p.accent}; border-radius: 1px`}></span></div>
    <div style="display: flex; gap: 10px; padding-bottom: 14px">
      <span style=${`flex: 1; height: 46px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 14px; display: flex; align-items: center; padding: 0 14px; font-size: 14px; color: ${p.muted}`}>${V.u.note}</span>
      <span style=${`height: 46px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 14px; display: flex; align-items: center; gap: 6px; padding: 0 12px; font-size: 14px; font-weight: 500`}>${icon('calendar', 16)}${V.u.today}</span>
      <span style=${`width: 46px; height: 46px; box-sizing: border-box; border: 1px solid ${p.line}; background: ${p.card}; border-radius: 14px; display: flex; align-items: center; justify-content: center`}>${icon('arrow-left-right', 18)}</span>
    </div>
    <div style=${`font-size: 12px; color: ${p.muted}; padding-bottom: 8px`}>${V.u.category}</div>
    <div style="display: flex; gap: 12px; overflow: hidden; margin: 0 -20px; padding: 0 20px 10px">
      ${V.phCats.map((c) => html`<button type="button" class="press" onClick=${c.run} style=${`flex: none; width: 44px; border: 0; background: transparent; padding: 0; cursor: pointer; display: flex; flex-direction: column; align-items: center; gap: 6px; font: 500 11px ${FONT}; color: ${p.text}`}><span style=${`width: 44px; height: 44px; border-radius: 14px; display: flex; align-items: center; justify-content: center; background: ${c.on ? p.text : p.tray}; color: ${c.on ? p.bg : p.ink2}; transition: background 200ms, color 200ms`}>${icon(c.icon, 20)}</span><span style="white-space: nowrap; margin: 0 -8px">${c.name}</span></button>`)}
    </div>
    <div style=${`font-size: 12px; color: ${p.muted}; padding-bottom: 8px`}>${income ? V.u.receivedIn : V.u.paidWith}</div>
    <div style="display: flex; gap: 12px; overflow: hidden; margin: 0 -20px; padding: 0 20px 6px">
      ${V.phPays.map((c) => html`<button type="button" class="press" onClick=${c.run} style=${`flex: none; width: 98px; height: 58px; box-sizing: border-box; border-radius: 14px; padding: 9px 10px; text-align: left; cursor: pointer; white-space: nowrap; font: 600 12px ${FONT}; display: flex; flex-direction: column; justify-content: space-between; ${c.style}; box-shadow: 0 0 0 ${c.on ? 2 : 0}px ${p.accent}; transition: box-shadow 200ms`}><span>${c.name}</span><span style="font: 500 10px 'Geist Mono', monospace; opacity: 0.8">${c.sub}</span></button>`)}
    </div>
    <div style="display: grid; grid-template-columns: repeat(3, 1fr); padding-top: 4px">
      ${KEYS.map((k) => html`<button type="button" class="press" onClick=${() => V.phKey(k)} aria-label=${k === 'del' ? V.u.del : k} style=${`height: 42px; border: 0; background: transparent; font: 400 24px ${FONT}; color: ${p.text}; cursor: pointer; display: flex; align-items: center; justify-content: center`}>${k === 'del' ? icon('delete', 24, p.text, 1.6) : k}</button>`)}
    </div>
    <button type="button" class="press" onClick=${V.phSave} style=${`position: absolute; left: 20px; right: 20px; bottom: 16px; height: 48px; border: 0; border-radius: 14px; background: ${p.accent}; opacity: ${V.phCanSave ? 1 : 0.45}; color: ${p.onAccent}; font: 600 15px ${FONT}; cursor: pointer; transition: opacity 200ms`}>${V.phCanSave ? V.u.save : V.u.enterAmount}</button>
  </div>`;
};

/** The phone, as the section's picture. */
export const phoneFrame = (V) => { p = V.p; const SCALE = V.phScale; return html`<div style=${`width: ${Math.round(390 * SCALE) + 18}px; flex: none; ${V.rv.phB}`}>
  <div style="padding: 9px; background: #16171B; border: 1px solid ${p.line}; border-radius: 44px; box-shadow: 0 30px 50px -24px rgba(22,23,27,0.55)">
    <div style=${`position: relative; width: ${Math.round(390 * SCALE)}px; height: ${Math.round(844 * SCALE)}px; border-radius: 36px; overflow: hidden; background: ${p.bg}`}>
      <div style=${`position: absolute; left: 0; top: 0; width: 390px; height: 844px; transform: scale(${SCALE}); transform-origin: 0 0; overflow: hidden; background: ${p.bg}; color: ${p.text}; font-family: ${FONT}; font-variant-numeric: tabular-nums`}>
        ${homeScreen(V)}
        ${bottomNav(V)}
        <div onClick=${V.phClose} style=${`position: absolute; inset: 0; z-index: 4; background: rgba(0,0,0,0.4); opacity: ${V.phScrimOp}; pointer-events: ${V.phScrimPe}; transition: opacity 300ms ease-out`}></div>
        ${addSheet(V)}
      </div>
    </div>
  </div>
</div>`; };
