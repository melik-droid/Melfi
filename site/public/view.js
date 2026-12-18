import { h } from './vendor/preact.module.js';
import htm from './vendor/htm.module.js';

import { cardFace, icon } from './ui.js';
import { demoSection } from './window.js';
import { phoneFrame } from './phone.js';
import { miniDemo } from './mini.js';

const html = htm.bind(h);


const logo = (V) => html`<div style="display: flex; align-items: center; gap: 10px">
  <svg width="30" height="30" viewBox="7.5 8 241 241" aria-hidden="true"><path style="fill: var(--accent)" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>
  <span class="hide-s" style="font-size: 22px; font-weight: 600; letter-spacing: -0.02em">melfi</span>
</div>`;

const lang = (V) => html`<div role="group" aria-label="Dil / Language" style="position: relative; display: flex; background: var(--tray); border-radius: 11px; padding: 2px">
  <div style="position: absolute; top: 2px; left: 2px; width: 34px; height: 32px; border-radius: 9px; background: var(--thumb); box-shadow: 0 1px 2px rgba(22,23,27,0.10), 0 0 0 1px rgba(22,23,27,0.04); transform: translateX(${V.isTr ? '0px' : '34px'}); transition: transform 300ms cubic-bezier(.32,.72,0,1)"></div>
  <button class="press" onClick=${V.setTr} aria-pressed=${V.isTr} aria-label="Türkçe" lang="tr" style=${`position: relative; border: 0; background: transparent; border-radius: 9px; width: 34px; height: 32px; padding: 0; font: 600 12px Geist, sans-serif; letter-spacing: 0.03em; cursor: pointer; color: ${V.isTr ? 'var(--text)' : 'var(--muted)'}; transition: color 200ms`}>TR</button>
  <button class="press" onClick=${V.setEn} aria-pressed=${V.isEn} aria-label="English" lang="en" style=${`position: relative; border: 0; background: transparent; border-radius: 9px; width: 34px; height: 32px; padding: 0; font: 600 12px Geist, sans-serif; letter-spacing: 0.03em; cursor: pointer; color: ${V.isEn ? 'var(--text)' : 'var(--muted)'}; transition: color 200ms`}>EN</button>
</div>`;

const themeBtn = (V) => html`<button type="button" class="press" onClick=${V.toggleDark} aria-pressed=${V.dark} aria-label=${V.t.dark} title=${V.t.dark} style="width: 36px; height: 36px; flex: none; border: 1px solid var(--line); background: var(--inner); color: var(--text); border-radius: 11px; padding: 0; display: flex; align-items: center; justify-content: center; cursor: pointer">${icon(V.dark ? 'sun' : 'moon', 18)}</button>`;

const menuBtn = (V) => html`<button type="button" class="press hd-menu" data-menu-btn onClick=${V.toggleMenu} aria-expanded=${V.menuOpen} aria-controls="site-menu" aria-label=${V.t.menu} style="width: 36px; height: 36px; flex: none; border: 1px solid var(--line); background: var(--inner); color: var(--text); border-radius: 11px; padding: 0; align-items: center; justify-content: center; cursor: pointer">${icon(V.menuOpen ? 'x' : 'menu', 18)}</button>`;

const menuRow = 'display: flex; align-items: center; justify-content: space-between; gap: 12px; width: 100%; min-height: 52px; box-sizing: border-box; padding: 0 16px; border: 0; border-top: 1px solid var(--line); background: transparent; color: var(--text); font: 500 15px Geist, sans-serif; text-align: left; cursor: pointer';

// The phone's version of the controls the wide header shows in a row.
const menuPanel = (V, pill) => html`<div class="hd-menu" style=${`position: relative; height: 0; max-width: ${pill ? 1120 : 1168}px; margin: 0 auto; pointer-events: none`}>
  <div id="site-menu" role="group" aria-label=${V.t.menu} style=${`pointer-events: ${V.menuOpen ? 'auto' : 'none'}; position: absolute; right: ${pill ? 0 : 16}px; top: 8px; width: 300px; max-width: calc(100vw - 32px); box-sizing: border-box; overflow: hidden; background: var(--card); border: 1px solid var(--line); border-radius: 18px; box-shadow: 0 24px 48px -24px rgba(22,23,27,0.45); opacity: ${V.menuOpen ? 1 : 0}; transform: ${V.menuOpen ? 'none' : 'translateY(-6px) scale(.98)'}; transform-origin: top right; visibility: ${V.menuOpen ? 'visible' : 'hidden'}; transition: opacity ${V.panMs}ms ease-out, transform ${V.panMs}ms cubic-bezier(.3,.75,.1,1), visibility 0s linear ${V.menuOpen ? 0 : V.panMs}ms`}>
    <div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 56px; padding: 0 12px 0 16px; font-size: 15px; font-weight: 500"><span>${V.t.langLabel}</span>${lang(V)}</div>
    <button type="button" role="switch" aria-checked=${V.dark} onClick=${V.toggleDark} style=${menuRow}>
      <span>${V.t.dark}</span>
      <span aria-hidden="true" style=${`position: relative; flex: none; width: 44px; height: 26px; border-radius: 13px; background: ${V.dark ? 'var(--accent)' : 'var(--line)'}; transition: background 200ms`}><span style=${`position: absolute; top: 3px; left: 3px; width: 20px; height: 20px; border-radius: 10px; background: ${V.dark ? 'var(--on-accent)' : '#fff'}; box-shadow: 0 1px 3px rgba(0,0,0,0.25); transform: translateX(${V.dark ? 18 : 0}px); transition: transform 220ms cubic-bezier(.32,.72,0,1), background 200ms`}></span></span>
    </button>
    <a href="https://github.com/melik-droid/Melfi" onClick=${V.closeMenu} style=${menuRow + '; text-decoration: none'}>GitHub</a>
    <a href="https://github.com/melik-droid/Melfi/releases/latest" onClick=${V.closeMenu} style=${menuRow + '; text-decoration: none'}>${V.t.android}</a>
  </div>
</div>`;

const gh = () => html`<a class="wide" href="https://github.com/melik-droid/Melfi" style="display: inline-flex; align-items: center; min-height: 36px; color: var(--muted); font-size: 14px; font-weight: 500">GitHub</a>`;
const cta = (V) => html`<a class="press" href="https://app.melfi.melik.dev" style="display: inline-flex; align-items: center; height: 36px; box-sizing: border-box; background: var(--accent); color: var(--on-accent); border-radius: 12px; padding: 0 14px; font-size: 14px; font-weight: 600; white-space: nowrap">${V.t.open}</a>`;

const strip = (V, edge) => html`<div style=${`overflow: hidden; max-height: ${V.stripH}px; opacity: ${V.stripOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms`}>
  <div style=${edge}>
    <div style="max-width: 1120px; margin: 0 auto; padding: 10px 24px; display: flex; align-items: center; gap: 16px">
      <span style="flex: none; min-width: 84px; font: 500 12px 'Geist Mono', monospace; color: var(--muted)">${V.stripDay}</span>
      <div aria-hidden="true" style="flex: 1; min-width: 0; display: flex; align-items: flex-end; gap: 3px; height: 28px">
        ${V.stripBars.map((b) => html`<div style=${`flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 2px; transition: background 200ms`}></div>`)}
      </div>
      <div style="flex: none; display: flex; align-items: baseline; gap: 6px; font-weight: 600; letter-spacing: -0.02em">
        <span class="wide" style="font-size: 12px; font-weight: 500; letter-spacing: 0; color: var(--muted)">${V.t.left}</span>
        <span style="font-size: 12px; color: var(--muted)">${V.stripEst}</span>
        <span style="display: inline-flex; align-items: baseline; font-size: 20px">
          <span>₺</span>
          <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
            ${V.stripDigits.map((g) => (g.d ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style=${`display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms`}>${V.stackTxt}</span></span>` : html`<span>${g.ch}</span>`))}
          </span>
        </span>
      </div>
    </div>
  </div>
</div>`;

// Flat bar at the top of the page; it turns into a floating pill once the page is scrolled.
const header = (V) => {
  const pill = V.navPill, ms = V.navMs, ease = 'cubic-bezier(.3,.75,.1,1)';
  const tr = (props) => props.map((p) => p + ' ' + ms + 'ms ' + ease).join(', ');
  return html`<header style="position: sticky; top: 0; z-index: 20; height: 0">
    <a class="skip" href="#main">${V.t.skip}</a>
    <div style=${`position: absolute; left: 0; right: 0; top: 0; padding: ${pill ? '12px 16px 0' : '0 0 0'}; pointer-events: none; transition: ${tr(['padding'])}`}>
      <div style=${`pointer-events: auto; max-width: ${pill ? 1120 : 1168}px; margin: 0 auto; box-sizing: border-box; border: 1px solid ${pill ? 'var(--line)' : 'transparent'}; border-radius: ${pill ? 22 : 0}px; background: ${pill ? 'var(--pill)' : 'transparent'}; box-shadow: ${pill ? '0 12px 30px -18px rgba(22,23,27,0.35)' : '0 0 0 rgba(22,23,27,0)'}; backdrop-filter: blur(${pill ? 14 : 0}px); -webkit-backdrop-filter: blur(${pill ? 14 : 0}px); overflow: hidden; transition: ${tr(['max-width', 'border-color', 'border-radius', 'background', 'box-shadow', 'backdrop-filter'])}`}>
        <div style=${`display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: ${pill ? '7px 7px 7px 16px' : '14px 24px'}; transition: ${tr(['padding'])}`}>
          ${logo(V)}
          <nav aria-label="Melfi" style="display: flex; align-items: center; gap: 14px"><span class="hd-full">${gh()}${lang(V)}${themeBtn(V)}</span>${cta(V)}${menuBtn(V)}</nav>
        </div>
        ${strip(V, 'border-top: 1px solid var(--line)')}
      </div>
      ${menuPanel(V, pill)}
    </div>
  </header>
  <div aria-hidden="true" style="height: 74px"></div>`;
};

// The page as markup. `V` is what Page.renderVals() returns.
export const view = (V) => html`<div style="font-family: Geist, system-ui, sans-serif; color: var(--text); background: var(--bg); font-variant-numeric: tabular-nums; overflow-x: clip">

${header(V)}

<main id="main" tabIndex="-1" style="outline: none">
<div style="position: relative; overflow: hidden">
  <div class="dots" aria-hidden="true" style="position: absolute; inset: 0; -webkit-mask-image: radial-gradient(ellipse 70% 62% at 50% 38%, #000 25%, transparent 78%); mask-image: radial-gradient(ellipse 70% 62% at 50% 38%, #000 25%, transparent 78%)"></div>
  <section class="hero" style="position: relative; max-width: 1120px; margin: 0 auto; padding: 24px 24px 64px; min-height: calc(100vh - 162px); min-height: calc(100svh - 162px); display: flex; gap: 32px; flex-wrap: wrap; align-items: center">
    <div style="flex: 1 1 460px; min-width: 0; display: flex; flex-direction: column; gap: 20px">
      <h1 style="margin: 0; font-size: clamp(40px, 6vw, 72px); line-height: 1.02; letter-spacing: -0.045em; font-weight: 600; max-width: 13ch; ${V.rv.h1}">${V.t.h1.map(([text, k]) => (k ? html`<span class=${'mk' + (V.markOn ? ' on' : '')}>${text}</span>` : text))}</h1>
      <p style="margin: 0; font-size: 19px; line-height: 1.55; color: var(--muted); max-width: 46ch; ${V.rv.lead}">${V.t.lead}</p>
      <div style="display: flex; gap: 12px; flex-wrap: wrap; align-items: center; ${V.rv.cta}">
        <a class="press" href="https://app.melfi.melik.dev" style="background: var(--accent); color: var(--on-accent); border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.openBrowser}</a>
        <a class="press" href="https://github.com/melik-droid/Melfi/releases/latest" style="background: var(--inner); color: var(--text); border: 1px solid var(--line); border-radius: 14px; padding: 14px 22px; font-weight: 600">${V.t.android}</a>
      </div>
      <span style="font-size: 13px; color: var(--muted); ${V.rv.cta}">${V.early}</span>
    </div>
    <div ref=${V.artRef} style=${`flex: 1 1 380px; min-width: 0; position: relative; height: ${Math.round(380 * V.artScale)}px; max-width: 460px; margin: 0 auto`}>
      <div style=${`position: absolute; left: 0; top: 0; width: 460px; height: 380px; transform: scale(${V.artScale}); transform-origin: 0 0`}>
      <div style="position: absolute; left: 0; top: 56px; z-index: ${V.zA}; ${V.rv.artA}">
        <button class="press" onClick=${V.swapCards} aria-label=${V.d.card1} style=${`display: block; padding: 0; border: 0; background: transparent; cursor: pointer; transform: ${V.tfA}; transition: transform ${V.cardMs}ms cubic-bezier(.3,.75,.1,1)`}>${cardFace({ skin: 'black', art: 0, name: V.d.card1, bank: V.d.bank, chip: V.u.days5, debt: '₺22.833', debtLabel: V.d.debt, last4: '4821', due: V.u.due(V.dm(30, 10)), left: V.u.leftOn('₺17.167') }, 280)}</button>
      </div>
      <div style="position: absolute; left: 118px; top: 150px; z-index: ${V.zB}; ${V.rv.artB}">
        <button class="press" onClick=${V.swapCards} aria-label=${V.d.card2} style=${`display: block; padding: 0; border: 0; background: transparent; cursor: pointer; transform: ${V.tfB}; transition: transform ${V.cardMs}ms cubic-bezier(.3,.75,.1,1)`}>${cardFace({ skin: 'forest', art: 1, name: V.d.card2, bank: V.d.bank2, chip: V.u.late, debt: '₺7.470', debtLabel: V.d.debt, last4: '0937', due: V.u.due(V.dm(12, 10)), left: '' }, 280)}</button>
      </div>
      <div style="position: absolute; right: 0; top: 0; z-index: 4; ${V.rv.artC}">
        <div style="background: var(--inner); border: 1px solid var(--line); border-radius: 18px; padding: 12px 14px; display: flex; align-items: center; gap: 10px; box-shadow: 0 14px 28px -16px rgba(22,23,27,0.35); font-size: 12px; line-height: 1.3">
          <svg width="40" height="40" viewBox="0 0 64 64" style="transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" style="stroke: var(--line)" stroke-width="8"/><circle cx="32" cy="32" r="26" fill="none" stroke-width="8" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${V.ringOff} style="stroke: var(--warn); transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) 700ms"/></svg>
          <span>${V.cn('Market')}<br/><b style="color: var(--warn)">${V.u.leftOf('₺580')}</b></span>
        </div>
      </div>
      <div style="position: absolute; left: 6px; top: 308px; z-index: 4; ${V.rv.artD}">
        <div style="background: var(--inner); border: 1px solid var(--line); border-radius: 18px; padding: 12px 14px; display: flex; align-items: center; justify-content: space-between; gap: 18px; width: 290px; box-sizing: border-box; box-shadow: 0 14px 28px -16px rgba(22,23,27,0.35); font-size: 13px; line-height: 1.35"><span><b style="font-weight: 600">${V.u.lateTitle(V.d.card2)}</b><br/><span style="color: var(--muted); font-size: 12px">${V.u.lateSub(V.dm(12, 10), '₺7.470')}</span></span><span style="color: var(--accent); font-weight: 600">${V.u.pay}</span></div>
      </div>
      </div>
    </div>
  </section>

  ${V.showWin ? demoSection(V) : miniDemo(V)}
</div>

<section class="screen" data-reveal="why" data-day="1" style="max-width: 760px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 18px">
  <h2 class="h2" style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.whyA}">${V.t.whyH}</h2>
  <div style=${`display: flex; flex-direction: column; gap: 24px; ${V.rv.whyB}`}>
    <p style="margin: 0; font-size: clamp(24px, 3.4vw, 30px); line-height: 1.42; letter-spacing: -0.02em; color: var(--muted); max-width: 40ch">${V.t.why[0]} <span style="color: var(--text)">${V.t.why[1]}</span></p>
    <div style="display: flex; align-items: center; gap: 10px; color: var(--muted); font-size: 15px; font-weight: 500">
      <svg width="22" height="22" viewBox="7.5 8 241 241" aria-hidden="true"><path style="fill: var(--accent)" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>
      <span>Melik</span>
    </div>
  </div>
</section>

<section class="screen" data-reveal="how" data-day="4" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 36px">
  <h2 class="h2" style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; max-width: 20ch; ${V.rv.how0}">${V.t.howH}</h2>
  <div style="display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 32px">
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how1}">
      <div style="height: 150px; background: var(--tray); border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 10px; padding: 0 20px">
        <div style="background: var(--inner); border: 1px solid var(--accent); border-radius: 12px; padding: 12px 14px; font-size: 15px; white-space: nowrap; overflow: hidden"><span style="background: var(--accent-soft); color: var(--accent); border-radius: 4px; box-shadow: 0 0 0 2px var(--accent-soft)">450</span> <span style="background: var(--warn-soft); color: var(--warn); border-radius: 4px; box-shadow: 0 0 0 2px var(--warn-soft)">${V.d.exA}</span> <span style="background: var(--income-soft); color: var(--income); border-radius: 4px; box-shadow: 0 0 0 2px var(--income-soft)">${V.d.exB}</span> <span style="background: var(--tray); color: var(--ink2); border-radius: 4px; box-shadow: 0 0 0 2px var(--tray)">${V.d.exC}</span></div>
        <div style="display: flex; gap: 6px; font-size: 12px; font-weight: 600"><span style="background: var(--accent-soft); color: var(--accent); border-radius: 8px; padding: 5px 9px">₺450</span><span style="background: var(--warn-soft); color: var(--warn); border-radius: 8px; padding: 5px 9px">${V.cn('Market')}</span><span style="background: var(--income-soft); color: var(--income); border-radius: 8px; padding: 5px 9px">${V.d.exCard}</span><span style="background: var(--inner); color: var(--ink2); border-radius: 8px; padding: 5px 9px">${V.d.exInst}</span></div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s1h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: var(--muted)">${V.showWin ? V.t.s1 : V.t.s1m}</p>
    </div>
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how2}">
      <div style="height: 150px; background: var(--tray); border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 8px; padding: 0 24px; font-size: 14px">
        <div style="background: var(--inner); border-radius: 12px; padding: 12px 14px; display: flex; justify-content: space-between"><span>${V.d.salary}</span><b>₺76.765</b></div>
        <div style="background: var(--inner); border-radius: 12px; padding: 12px 14px; display: flex; justify-content: space-between"><span>${V.d.card1} · ${V.d.debt}</span><b>₺22.833</b></div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s2h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: var(--muted)">${V.t.s2}</p>
    </div>
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how3}">
      <div style="height: 150px; background: var(--tray); border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 6px; padding: 0 24px">
        <div style="font-size: 13px; color: var(--muted)">${V.u.leftMonth}</div>
        <div style="font-size: 38px; font-weight: 600; letter-spacing: -0.03em">₺20.157</div>
        <div style="font-size: 13px; color: var(--danger)">${V.u.vs('−₺1.453')}</div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s3h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: var(--muted)">${V.t.s3}</p>
    </div>
  </div>
</section>

<section class="screen" data-reveal="tak" data-day="15" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 32px">
  <div style="display: flex; gap: 48px; flex-wrap: wrap; align-items: flex-start">
    <div style="flex: 1 1 300px; min-width: 0; max-width: 420px; display: flex; flex-direction: column; gap: 16px">
      <h2 class="h2" style="margin: 0; font-size: 40px; line-height: 1.08; letter-spacing: -0.035em; font-weight: 600; ${V.rv.tk0}">${V.t.tkH}</h2>
      <p style="margin: 0; font-size: 17px; line-height: 1.6; color: var(--muted); ${V.rv.tk0}">${V.t.tk}</p>
    </div>
    <div style="flex: 2 1 540px; min-width: 0; background: var(--inner); border: 1px solid var(--line); border-radius: 24px; padding: 24px; display: flex; flex-direction: column; gap: 20px; box-shadow: 0 24px 48px -32px rgba(22,23,27,0.3); ${V.rv.tk1}">
      <div style="display: flex; gap: 20px; flex-wrap: wrap">
        <label style="flex: 1 1 200px; min-width: 0; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: var(--muted)">
          <span style="display: flex; justify-content: space-between"><span>${V.t.tkBuy}</span><b style="color: var(--text); font-family: 'Geist Mono', monospace">${V.tkBuyText}</b></span>
          <input type="range" min="1" max="30" step="1" value=${V.tkBuy} onInput=${V.onBuy} aria-label=${V.t.tkBuy}/>
        </label>
        <label style="flex: 1 1 200px; min-width: 0; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: var(--muted)">
          <span style="display: flex; justify-content: space-between"><span>${V.t.tkCut}</span><b style="color: var(--accent); font-family: 'Geist Mono', monospace">${V.tkCutText}</b></span>
          <input type="range" min="1" max="31" step="1" value=${V.tkCut} onInput=${V.onCut} aria-label=${V.t.tkCut}/>
        </label>
        <div style="flex: 0 0 auto; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: var(--muted)">
          <span>${V.t.tkCount}</span>
          <div role="group" aria-label=${V.t.tkCount} style="position: relative; display: flex; background: var(--tray); border-radius: 12px; padding: 3px">
            <div style="position: absolute; top: 3px; left: 3px; width: 48px; height: 34px; border-radius: 9px; background: var(--thumb); transform: translateX(${V.tkPillX}); transition: transform 300ms cubic-bezier(.32,.72,0,1)"></div>
            ${V.tkCounts.map((c) => html`<button type="button" class="press" onClick=${c.run} aria-pressed=${c.on} style="position: relative; width: 48px; height: 34px; border: 0; background: transparent; border-radius: 9px; font: 600 14px Geist, sans-serif; color: var(--text); cursor: pointer">${c.label}</button>`)}
          </div>
        </div>
      </div>
      <div style="display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 8px">
        ${V.tkCols.map((c) => html`
          <div style="min-width: 0; display: flex; flex-direction: column; gap: 8px">
            <div style="font-size: 13px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">${c.name}</div>
            <div aria-hidden="true" style="position: relative; height: 14px">
              <div style="position: absolute; left: 0; right: 0; top: 6px; height: 2px; background: var(--line); border-radius: 1px"></div>
              <div style="position: absolute; top: 0; width: 2px; height: 14px; margin-left: -1px; background: var(--accent); border-radius: 1px; left: ${c.cx}%; transition: left ${V.scrubMs}ms cubic-bezier(.3,.75,.1,1)"></div>
              <div style="position: absolute; top: 2px; width: 10px; height: 10px; box-sizing: border-box; margin-left: -5px; border: 2px solid var(--text); border-radius: 50%; background: var(--inner); left: ${c.bx}%; opacity: ${c.bo}; transition: left ${V.scrubMs}ms cubic-bezier(.3,.75,.1,1)"></div>
            </div>
            <div class="wide" style="font: 500 11px 'Geist Mono', monospace; color: var(--muted); white-space: nowrap">${c.cutText}</div>
            <div style="height: 58px; box-sizing: border-box; border-radius: 12px; display: flex; flex-direction: column; justify-content: center; align-items: center; gap: 2px; font-size: 14px; font-weight: 600; background: ${c.bg}; color: ${c.ink}; border: 1px dashed ${c.bd}; transform: ${c.tf}; transition: background 450ms cubic-bezier(.3,.75,.1,1), border-color 450ms, transform 450ms cubic-bezier(.3,.75,.1,1)">
              <span>${c.amt}</span><span style="font-size: 11px; font-weight: 500">${c.sub}</span>
            </div>
          </div>
        `)}
      </div>
      <div style="display: flex; flex-direction: column; gap: 4px; font-size: 14px; line-height: 1.5">
        <span style="color: var(--text); font-weight: 600">${V.tkNote1}</span>
        <span style="color: var(--muted)">${V.tkNote2}</span>
      </div>
    </div>
  </div>
</section>

<section class="screen" data-reveal="more" data-day="24" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 24px">
  <h2 class="h2" style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.m0}">${V.t.moreH}</h2>
  <div class="g3">
    <div class="span2" style="min-width: 0; background: var(--tray); border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 18px; ${V.rv.m1}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f1h}</h3><p style="margin: 0; font-size: 15px; color: var(--muted); line-height: 1.55">${V.t.f1}</p></div>
      <div style="background: var(--inner); border-radius: 14px; padding: 18px">
        <div style="display: flex; justify-content: space-between; font-size: 14px"><span>${V.d.phone}</span><span><b>₺2.000</b> ${V.d.perMonth}</span></div>
        <div style="display: grid; grid-template-columns: repeat(6, minmax(0, 1fr)); gap: 4px; margin: 12px 0 8px">
          ${V.segsI.map((s) => html`<div style="height: 8px; background: var(--line); border-radius: 4px; overflow: hidden"><div style="height: 8px; background: var(--text); transform-origin: left; transform: scaleX(${s.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${s.delay}ms"></div></div>`)}
        </div>
        <div style="display: flex; justify-content: space-between; align-items: center; gap: 12px; flex-wrap: wrap">
          <span style="font-size: 12px; color: var(--muted)">${V.instText}</span>
          <button class="press" onClick=${V.payInst} style="border: 1px solid var(--line); background: var(--inner); border-radius: 12px; padding: 10px 14px; font: 600 13px Geist, sans-serif; cursor: pointer; min-height: 40px">${V.instBtn}</button>
        </div>
      </div>
    </div>
    <div style="flex: 1 1 300px; min-width: 0; background: var(--accent-soft); border-radius: 22px; padding: 28px; display: flex; flex-direction: column; justify-content: space-between; gap: 18px; ${V.rv.m2}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f2h}</h3><p style="margin: 0; font-size: 15px; color: var(--ink2); line-height: 1.55">${V.t.f2}</p></div>
      <div>
        <div style="overflow: hidden; max-height: ${V.recH}px; opacity: ${V.recOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out">
          <div style="background: var(--inner); border-radius: 14px; padding: 12px 14px; display: flex; justify-content: space-between; align-items: center; font-size: 14px"><span>${V.d.electric}<br/><span style="font-size: 12px; color: var(--muted)">${V.dm(25, 10)} · ₺910</span></span><button class="press" onClick=${V.confirmRec} style="border: 0; background: var(--accent); color: var(--on-accent); border-radius: 10px; padding: 10px 14px; font: 600 13px Geist, sans-serif; cursor: pointer; min-height: 40px">${V.u.confirm}</button></div>
        </div>
        <div style="overflow: hidden; max-height: ${V.rtH}px; opacity: ${V.rtOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms">
          <div style="background: var(--text); color: var(--bg); border-radius: 14px; padding: 12px 14px; display: flex; justify-content: space-between; align-items: center; font-size: 14px"><span>${V.d.electric} ${V.u.confirmed}</span><button class="press" onClick=${V.undoRec} style="border: 0; background: transparent; color: var(--link-inv); font: 600 13px Geist, sans-serif; cursor: pointer; padding: 8px; min-height: 40px">${V.u.undo}</button></div>
        </div>
      </div>
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid var(--line); border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m3}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f3h}</h3><p style="margin: 0; font-size: 15px; color: var(--muted); line-height: 1.55">${V.t.f3}</p></div>
      ${V.meters.map((m) => html`
        <div style="font-size: 13px"><div style="display: flex; justify-content: space-between; padding-bottom: 5px"><span>${m.name}</span><b style="color: ${m.ink}">${m.text}</b></div><div style="height: 7px; background: var(--line); border-radius: 4px; overflow: hidden"><div style="height: 7px; background: ${m.color}; transform-origin: left; transform: scaleX(${m.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${m.delay}ms"></div></div></div>
      `)}
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid var(--line); border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m4}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f4h}</h3><p style="margin: 0; font-size: 15px; color: var(--muted); line-height: 1.55">${V.t.f4}</p></div>
      ${V.debts.map((m) => html`
        <div style="font-size: 13px"><div style="display: flex; justify-content: space-between; padding-bottom: 5px"><span>${m.name}</span><b>${m.text}</b></div><div style="height: 7px; background: var(--line); border-radius: 4px; overflow: hidden"><div style="height: 7px; background: var(--text); transform-origin: left; transform: scaleX(${m.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${m.delay}ms"></div></div></div>
      `)}
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid var(--line); border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m5}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f5h}</h3><p style="margin: 0; font-size: 15px; color: var(--muted); line-height: 1.55">${V.t.f5}</p></div>
      <div style="background: var(--tray); border-radius: 12px; padding: 12px 14px; font: 500 12px/1.7 'Geist Mono', monospace; color: var(--ink2)">${V.u.monthYear}<br/>${V.u.inW}  ₺48.500<br/>${V.u.outW}  ₺28.343<br/>${V.t.left}  ₺20.157</div>
    </div>
    <div style="grid-column: 1 / -1; min-width: 0; border: 1px solid var(--line); border-radius: 22px; padding: 28px; display: flex; flex-wrap: wrap; align-items: center; gap: 18px 40px; ${V.rv.m6}">
      <div style="flex: 1 1 300px; min-width: 0"><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f6h}</h3><p style="margin: 0; font-size: 15px; color: var(--muted); line-height: 1.55">${V.t.f6}</p></div>
      <div style="flex: 1 1 320px; min-width: 0; display: flex; flex-direction: column; gap: 14px">
        ${V.goals.map((m) => html`
          <div style="font-size: 13px"><div style="display: flex; justify-content: space-between; align-items: center; gap: 12px; padding-bottom: 5px"><span style="display: inline-flex; align-items: center; gap: 8px"><span aria-hidden="true" style="width: 8px; height: 8px; border-radius: 4px; background: var(--accent)"></span>${m.name}</span><b>${m.text}</b></div><div style="height: 7px; background: var(--line); border-radius: 4px; overflow: hidden"><div style="height: 7px; background: var(--accent); transform-origin: left; transform: scaleX(${m.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${m.delay}ms"></div></div></div>
        `)}
      </div>
    </div>
  </div>
</section>

<section class="screen" data-reveal="phone" data-day="25" style="max-width: 1120px; margin: 128px auto 0; padding: 0 24px">
  <div style="background-color: var(--accent-soft); background-image: radial-gradient(circle,var(--dot-accent) 1.3px,transparent 1.4px); background-size: 22px 22px; border-radius: 32px; padding: 40px ${V.phPad}px; display: flex; gap: 56px; flex-wrap: wrap; align-items: center; justify-content: center">
    <div style="flex: 1 1 340px; min-width: 0; display: flex; flex-direction: column; gap: 18px; ${V.rv.phA}">
      <h2 class="h2" style="margin: 0; font-size: 40px; line-height: 1.1; letter-spacing: -0.03em; font-weight: 600">${V.t.phoneH}</h2>
      <p style="margin: 0; font-size: 17px; line-height: 1.6; color: var(--ink2)">${V.t.phone}</p>
      <p style="margin: 0; font-size: 14px; color: var(--accent); font-weight: 600">${V.t.phoneHint}</p>
    </div>
    ${phoneFrame(V)}
  </div>
</section>

<section class="screen" data-reveal="log" data-day="28" style="max-width: 760px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 22px">
  <h2 class="h2" style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.log0}">${V.t.logH}</h2>
  <div style=${`display: flex; flex-direction: column; ${V.rv.log1}`}>
    ${V.releases.map((r) => html`<div style="border-top: 1px solid var(--line); padding: 22px 0; display: flex; gap: 12px 32px; flex-wrap: wrap">
      <div style="flex: 0 0 140px"><div style="font-size: 20px; font-weight: 600">${r.v}</div><div style="font-size: 13px; color: var(--muted)">${r.date}</div></div>
      <div style="flex: 1 1 280px; min-width: 0">
        <ul style="margin: 0; padding-left: 18px; font-size: 15px; line-height: 1.9; color: var(--ink2)">${r.items.map((x) => html`<li>${x}</li>`)}</ul>
      </div>
    </div>`)}
  </div>
  <a href="https://github.com/melik-droid/Melfi/releases" style="font-weight: 600; padding: 8px 0; ${V.rv.log2}">${V.t.allLog}</a>
</section>

<section class="screen" data-reveal="end" data-day="30" style="max-width: 1120px; margin: 128px auto 0; padding: 0 24px 96px">
  <div style="position: relative; overflow: hidden; background: var(--hero); color: #EDEEF1; border-radius: 32px; padding: 88px 40px; display: flex; flex-direction: column; gap: 28px; align-items: flex-start">
    <svg width="520" height="520" viewBox="7.5 8 241 241" aria-hidden="true" style="position: absolute; right: -90px; bottom: -150px"><path style="fill: var(--ghost)" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>
    <h2 style="position: relative; margin: 0; font-size: clamp(34px, 5vw, 60px); line-height: 1.05; letter-spacing: -0.04em; font-weight: 600; max-width: 14ch; ${V.rv.end0}">${V.t.endH}</h2>
    <div style="position: relative; display: flex; gap: 12px; flex-wrap: wrap; ${V.rv.end1}">
      <a class="press" href="https://app.melfi.melik.dev" style="background: var(--accent); color: var(--on-accent); border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.openBrowser}</a>
      <a class="press" href="https://github.com/melik-droid/Melfi/releases/latest" style="background: var(--inner); color: var(--text); border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.android}</a>
      <a href="https://github.com/melik-droid/Melfi" style="color: #7D9BFF; font-weight: 600; padding: 15px 10px">${V.t.source}</a>
    </div>
  </div>
</section>

</main>

<footer style="border-top: 1px solid var(--line)">
  <div style="max-width: 1120px; margin: 0 auto; padding: 24px; display: flex; justify-content: space-between; gap: 16px; flex-wrap: wrap; font-size: 13px; color: var(--muted)">
    <span>Melik · MIT</span>
    <span style="display: flex; gap: 18px"><a href="https://github.com/melik-droid/Melfi" style="color: var(--muted)">GitHub</a><a href="https://melik.dev" style="color: var(--muted)">melik.dev</a></span>
  </div>
</footer>
</div>`;
