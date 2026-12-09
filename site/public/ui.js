// Small pieces the app screens are made of: icons, key caps, rolling figures, card faces.
import { h } from './vendor/preact.module.js';
import htm from './vendor/htm.module.js';
import { ICONS } from './icons.js';

export const html = htm.bind(h);

/** A Lucide icon. */
export const icon = (name, size = 20, color = 'currentColor', stroke = 2) =>
  h('svg', {
    width: size, height: size, viewBox: '0 0 24 24', fill: 'none', stroke: color,
    'stroke-width': stroke, 'stroke-linecap': 'round', 'stroke-linejoin': 'round',
    'aria-hidden': 'true', style: 'flex: none', dangerouslySetInnerHTML: { __html: ICONS[name] },
  });

/** One key of a shortcut, drawn as a small key top. */
export const keycap = (p, label, onAccent = false) => html`<span style=${`display: inline-flex; align-items: center; justify-content: center; min-width: 20px; height: 20px; box-sizing: border-box; padding: 0 5px; border-radius: 5px; font: 500 11px Geist, Inter, sans-serif; background: ${onAccent ? 'rgba(255,255,255,0.16)' : p.inner}; border: 1px solid ${onAccent ? 'rgba(255,255,255,0.32)' : p.line}; color: ${onAccent ? p.onAccent : p.muted}`}>${label}</span>`;

/** Amount digits that roll when they change (the app's Motion.roll). */
export const roll = (V, digits) => digits.map((g) => g.d
  ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style=${`display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms`}>${V.stackTxt}</span></span>`
  : html`<span>${g.ch}</span>`);

/** The figure with its lira sign; `size` in px. */
export const figure = (V, digits, size, weight = 600) => html`<div style=${`display: flex; align-items: baseline; font-size: ${size}px; font-weight: ${weight}; letter-spacing: -0.03em; line-height: 1`}><span>₺</span><span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">${roll(V, digits)}</span></div>`;

const SKINS = {
  black: { stops: '#2B2D34 0%, #121317 58%, #1E2026 100%', line: 'rgba(255,255,255,0.16)', edge: '#34363E' },
  forest: { stops: '#2A6355 0%, #163D34 60%, #215145 100%', line: 'rgba(255,255,255,0.17)', edge: '#2A5A4E' },
};

const pattern = (kind, color) => {
  if (kind === 0) return [40, 70, 100, 130, 160].map((r) => `<circle cx="350" cy="150" r="${r}"/>`).join('');
  const waves = [0, 1, 2, 3].map((k) => { const o = 20 * k; return `<path d="M-5 ${140 + o}C80 ${95 + o} 160 ${190 + o} 240 ${145 + o}S340 ${105 + o} 360 ${120 + o}"/>`; });
  return waves.join('');
};

/** A card as the app draws it (lib/features/wallet/card_face.dart), 350 x 221 scaled to `width`. */
export const cardFace = ({ skin = 'black', art = 0, name, bank, chip, debt, debtLabel = 'borç', last4, due, left }, width, p) => {
  const k = SKINS[skin], scale = width / 350;
  const text = (size, weight, op = 1) => `font-size: ${size}px; font-weight: ${weight}; opacity: ${op}; line-height: 1.25; white-space: nowrap`;
  return html`<div style=${`width: ${width}px; height: ${Math.round(221 * scale)}px; flex: none`}>
    <div style=${`position: relative; width: 350px; height: 221px; box-sizing: border-box; transform: scale(${scale}); transform-origin: 0 0; border-radius: 18px; border: 1px solid ${k.edge}; background: linear-gradient(to bottom right, ${k.stops}); color: #fff; overflow: hidden; box-shadow: 0 14px 24px -16px rgba(14,15,18,0.55); font-variant-numeric: tabular-nums`}>
      <svg width="350" height="221" viewBox="0 0 350 221" fill="none" stroke=${k.line} stroke-width="1.25" style="position: absolute; left: 0; top: 0" aria-hidden="true" dangerouslySetInnerHTML=${{ __html: pattern(art) }}></svg>
      <div style="position: absolute; left: 20px; right: 20px; top: 14px; display: flex; align-items: flex-start; gap: 8px">
        <div style="flex: 1; min-width: 0"><div style=${text(18, 600) + '; letter-spacing: -0.36px'}>${name}</div><div style=${text(12, 400, 0.74)}>${bank}</div></div>
        ${chip ? html`<span style="margin-top: 3px; background: #FFE08A; color: #4A3300; border-radius: 10px; padding: 2px 8px; font: 600 10px/1.4 Geist, Inter, sans-serif">${chip}</span>` : null}
        <div style="text-align: right"><div style=${text(18, 600) + '; letter-spacing: -0.36px'}>${debt}</div><div style=${text(12, 400, 0.74)}>${debtLabel}</div></div>
      </div>
      <svg width="46" height="35" viewBox="0 0 46 35" style="position: absolute; left: 20px; top: 82px" aria-hidden="true"><rect x="0.5" y="0.5" width="45" height="34" rx="6.5" fill="#D9BE7E" stroke="#B59653"/><path d="M0 12h14c3 0 4 2 4 4v3c0 2-1 4-4 4H0M46 12H32c-3 0-4 2-4 4v3c0 2 1 4 4 4h14M18 17h10M23 0v11c0 2-2 3-5 3M23 35V24c0-2 2-3 5-3" fill="none" stroke="#9C7F41"/></svg>
      <div style="position: absolute; left: 76px; top: 88px; opacity: 0.8">${icon('nfc', 24, '#fff')}</div>
      ${last4 ? html`<div style="position: absolute; left: 20px; right: 20px; bottom: 48px; font: 500 17px/1.25 'Geist Mono', monospace; letter-spacing: 1.7px">•••• •••• •••• ${last4}</div>` : null}
      <div style="position: absolute; left: 20px; right: 20px; bottom: 16px; display: flex; justify-content: space-between; gap: 12px"><span style=${text(11, 400, 0.8)}>${due}</span><span style=${text(12, 600)}>${left}</span></div>
    </div>
  </div>`;
};
