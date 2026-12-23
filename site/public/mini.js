// The demo on a phone-sized screen: the quick-add line and the month's figure in one column,
// where the wide window (window.js) would not fit.
import { html, icon, figure } from './ui.js';

const row = (p, e) => html`<div style=${`overflow: hidden; max-height: ${e.maxH}px; opacity: ${e.op}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms`}>
  <div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 14px; padding: 10px 12px; margin-bottom: 8px; display: flex; align-items: center; gap: 12px; transition: background 300ms`}>
    <span style=${`width: 34px; height: 34px; border-radius: 11px; background: ${p.tray}; color: ${p.ink2}; display: flex; align-items: center; justify-content: center; flex: none`}>${icon(e.icon, 18)}</span>
    <span style="flex: 1; min-width: 0; font-size: 15px; font-weight: 500; overflow: hidden">${e.name}<span style=${`display: block; font-size: 12px; font-weight: 400; color: ${p.muted}; white-space: nowrap; overflow: hidden; text-overflow: ellipsis`}>${e.sub}</span></span>
    <b style="font-size: 16px; font-weight: 600; white-space: nowrap">${e.amount}</b>
  </div>
</div>`;

export const miniDemo = (V) => {
  const p = V.p;
  return html`<section aria-label="Melfi" class="demo" style="position: relative; max-width: 560px; margin: 0 auto; padding: 8px 16px 0; box-sizing: border-box">
    <div class="chips" style=${`display: flex; gap: 8px; flex-wrap: wrap; align-items: center; padding: 0 4px 12px; font-size: 14px; color: var(--muted); ${V.rv.chips}`}>
      <span style="margin-right: 4px">${V.t.tryIt}</span>
      ${V.chips.map((c) => html`<button class="press" onClick=${c.run} style="border: 1px solid var(--line); background: var(--inner); border-radius: 10px; padding: 8px 12px; font: 500 13px 'Geist Mono', monospace; color: var(--text); cursor: pointer; min-height: 40px">${c.label}</button>`)}
      ${V.hasEntries ? html`<button class="press" onClick=${V.reset} style="border: 0; background: transparent; color: var(--accent); font: 600 14px Geist, Inter, sans-serif; cursor: pointer; padding: 8px 6px; min-height: 40px">${V.t.reset}</button>` : null}
    </div>
    <div style=${`position: relative; background: ${p.bg}; color: ${p.text}; border: 1px solid ${p.line}; border-radius: 22px; padding: 14px; display: flex; flex-direction: column; gap: 14px; box-shadow: 0 30px 60px -36px rgba(22,23,27,0.32); transition: background 300ms, border-color 300ms; ${V.rv.tA}`}>
      <form data-mini onSubmit=${V.submit} style=${`margin: 0; background: ${p.card}; border: 1px solid ${p.line}; border-radius: 16px; padding: 12px 14px; transition: background 300ms`}>
        <div style=${`font-size: 12px; color: ${p.muted}; padding-bottom: 6px`}>${V.u.addExpense}</div>
        <div style="position: relative; height: 30px">
          <div aria-hidden="true" style="position: absolute; inset: 0; white-space: pre; font: 400 18px/30px Geist, Inter, sans-serif; overflow: hidden; pointer-events: none">
            ${V.segs.map((sg) => html`<span style=${`background: ${sg.bg}; color: ${sg.ink}; box-shadow: 0 0 0 2px ${sg.bg}; border-radius: 4px`}>${sg.text}</span>`)}
          </div>
          <input id="qa-input" class="qa" type="text" value=${V.qaText} onInput=${V.onQa} onFocus=${V.stopAuto} placeholder=${V.d.qaPhShort} autoComplete="off" autoCapitalize="off" autoCorrect="off" spellcheck="false" aria-label=${V.u.expense} style=${`position: absolute; inset: 0; width: 100%; box-sizing: border-box; border: 0; outline: 0; padding: 0; background: transparent; font: 400 18px/30px Geist, Inter, sans-serif; color: transparent; caret-color: ${p.text}`}/>
        </div>
        <div style="display: flex; gap: 6px; flex-wrap: wrap; margin-top: 10px; min-height: 28px">
          ${V.qaChips.map((c) => html`<span style=${`background: ${c.bg}; color: ${c.ink}; border-radius: 8px; padding: 4px 8px; font-size: 12px; transition: background 250ms, color 250ms`}>${c.label}</span>`)}
        </div>
        <div style=${`display: flex; justify-content: flex-end; margin-top: 12px; padding-top: 10px; border-top: 1px solid ${p.line}`}>
          <button type="submit" class="press" style=${`border: 0; border-radius: 14px; padding: 0 22px; height: 46px; font: 600 15px Geist, Inter, sans-serif; cursor: pointer; background: ${V.addBg}; color: ${V.addInk}; transition: background 250ms, color 250ms`}>${V.u.add}</button>
        </div>
      </form>
      <div style=${`background: ${p.card}; border: 1px solid ${p.tileLine}; box-shadow: ${p.shadow}; border-radius: 20px; padding: 16px; display: flex; flex-direction: column; gap: 10px; transition: background 300ms`}>
        <div style="display: flex; justify-content: space-between; align-items: center; gap: 8px; flex-wrap: wrap"><span style=${`font-size: 13px; color: ${p.muted}`}>${V.u.leftMonth}</span><span style=${`background: ${p.dangerSoft}; color: ${p.dangerInk}; border-radius: 12px; padding: 4px 10px; font-size: 12px; font-weight: 500; white-space: nowrap`}>${V.vs}</span></div>
        <div style=${`color: ${p.text}`}>${figure(V, V.leftDigits, 40)}</div>
        <div style=${`display: flex; gap: 6px 16px; flex-wrap: wrap; font-size: 13px; color: ${p.muted}`}>
          <span>${V.u.inW} <b style=${`font-weight: 600; color: ${p.text}`}>${V.inc}</b> <span style=${`color: ${p.income}`}>${V.gelenDelta}</span></span>
          <span>${V.u.outW} <b style=${`font-weight: 600; color: ${p.text}`}>${V.outc}</b> <span style=${`color: ${p.dangerInk}`}>${V.gidenDelta}</span></span>
        </div>
      </div>
      <div>
        <div style=${`font-size: 13px; color: ${p.muted}; padding: 0 2px 8px`}>${V.u.today}</div>
        ${V.rows.map((e) => row(p, e))}
      </div>
      <div style=${`position: absolute; left: 0; right: 0; bottom: 14px; display: flex; justify-content: center; pointer-events: none; z-index: 6`}>
        <div style=${`overflow: hidden; max-height: ${V.toastH}px; opacity: ${V.toastOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms; pointer-events: auto`}>
          <div style=${`background: ${p.text}; color: ${p.bg}; border-radius: 14px; padding: 8px 8px 8px 16px; display: flex; align-items: center; gap: 14px; font-size: 14px; margin-bottom: 4px; box-shadow: 0 10px 24px rgba(0,0,0,0.25)`}><span>${V.toastText}</span>${V.toastUndo ? html`<button type="button" class="press" onClick=${V.undo} style="border: 0; background: transparent; color: var(--link-inv); font: 600 13px Geist, Inter, sans-serif; cursor: pointer; padding: 8px 10px; min-height: 40px">${V.u.undo}</button>` : null}</div>
        </div>
      </div>
    </div>
    <p style="margin: 14px 4px 0; font-size: 13px; color: var(--muted); text-align: center">${V.t.demoNoteMini}</p>
  </section>`;
};
