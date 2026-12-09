import { h } from './vendor/preact.module.js';
import htm from './vendor/htm.module.js';

const html = htm.bind(h);

// The page as markup. `V` is what Page.renderVals() returns.
export const view = (V) => html`<div style="font-family: Geist, system-ui, sans-serif; color: #16171B; background: #FCFCFD; font-variant-numeric: tabular-nums; overflow-x: clip">

<header style="position: sticky; top: 0; z-index: 20; background: rgba(252,252,253,0.95); backdrop-filter: blur(10px)">
  <div style="max-width: 1120px; margin: 0 auto; padding: 14px 24px; display: flex; align-items: center; justify-content: space-between; gap: 16px; flex-wrap: wrap">
    <div style="display: flex; align-items: center; gap: 10px">
      <svg width="30" height="30" viewBox="7.5 8 241 241" aria-hidden="true"><path fill="#2D5BE3" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>
      <span class="hide-s" style="font-size: 22px; font-weight: 600; letter-spacing: -0.02em">melfi</span>
    </div>
    <div style="display: flex; align-items: center; gap: 12px; flex-wrap: wrap">
      <div role="group" aria-label="Dil / Language" style="position: relative; display: flex; background: #F3F4F6; border-radius: 12px; padding: 3px">
        <div style="position: absolute; top: 3px; left: 3px; width: 44px; height: 38px; border-radius: 9px; background: #fff; transform: translateX(${V.langX}); transition: transform 300ms cubic-bezier(.32,.72,0,1)"></div>
        <button class="press" onClick=${V.setTr} aria-pressed=${V.isTr} style="position: relative; border: 0; background: transparent; border-radius: 9px; width: 44px; height: 38px; font: 600 13px Geist, sans-serif; cursor: pointer; color: #16171B">TR</button>
        <button class="press" onClick=${V.setEn} aria-pressed=${V.isEn} style="position: relative; border: 0; background: transparent; border-radius: 9px; width: 44px; height: 38px; font: 600 13px Geist, sans-serif; cursor: pointer; color: #16171B">EN</button>
      </div>
      <a class="wide" href="https://github.com/melik-droid/Melfi" style="color: #62656D; font-size: 14px; font-weight: 500">GitHub</a>
      <a class="press" href="https://app.melfi.melik.dev" style="background: #2D5BE3; color: #fff; border-radius: 14px; padding: 12px 18px; font-size: 14px; font-weight: 600">${V.t.open}</a>
    </div>
  </div>
  <div style="overflow: hidden; max-height: ${V.stripH}px; opacity: ${V.stripOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms">
    <div style="border-top: 1px solid #E4E5E9">
      <div style="max-width: 1120px; margin: 0 auto; padding: 10px 24px; display: flex; align-items: center; gap: 16px">
        <span style="flex: none; min-width: 84px; font: 500 12px 'Geist Mono', monospace; color: #62656D">${V.stripDay}</span>
        <div aria-hidden="true" style="flex: 1; min-width: 0; display: flex; align-items: flex-end; gap: 3px; height: 28px">
          ${V.stripBars.map((b) => html`<div style="flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 2px; transition: background 200ms"></div>`)}
        </div>
        <div style="flex: none; display: flex; align-items: baseline; gap: 6px; font-weight: 600; letter-spacing: -0.02em">
          <span class="wide" style="font-size: 12px; font-weight: 500; letter-spacing: 0; color: #62656D">${V.t.left}</span>
          <span style="font-size: 12px; color: #62656D">${V.stripEst}</span>
          <span style="display: inline-flex; align-items: baseline; font-size: 20px">
          <span>₺</span>
          <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
            ${V.stripDigits.map((g) => html`
              ${(g.d) ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style="display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms">${V.stackTxt}</span></span>` : null}
              ${(g.s) ? html`<span>${g.ch}</span>` : null}
            `)}
          </span>
          </span>
        </div>
      </div>
    </div>
  </div>
</header>

<div style="position: relative; overflow: hidden">
  <div class="dots" aria-hidden="true" style="position: absolute; inset: 0; -webkit-mask-image: radial-gradient(ellipse 70% 62% at 50% 38%, #000 25%, transparent 78%); mask-image: radial-gradient(ellipse 70% 62% at 50% 38%, #000 25%, transparent 78%)"></div>
  <section style="position: relative; max-width: 1120px; margin: 0 auto; padding: 56px 24px 0; display: flex; gap: 32px; flex-wrap: wrap; align-items: center">
    <div style="flex: 1 1 460px; min-width: 0; display: flex; flex-direction: column; gap: 20px">
      <h1 style="margin: 0; font-size: clamp(40px, 6vw, 72px); line-height: 1.02; letter-spacing: -0.045em; font-weight: 600; max-width: 13ch; ${V.rv.h1}">${V.t.h1}</h1>
      <p style="margin: 0; font-size: 19px; line-height: 1.55; color: #62656D; max-width: 46ch; ${V.rv.lead}">${V.t.lead}</p>
      <div style="display: flex; gap: 12px; flex-wrap: wrap; align-items: center; ${V.rv.cta}">
        <a class="press" href="https://app.melfi.melik.dev" style="background: #2D5BE3; color: #fff; border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.openBrowser}</a>
        <a class="press" href="https://github.com/melik-droid/Melfi/releases/latest" style="background: #fff; color: #16171B; border: 1px solid #E4E5E9; border-radius: 14px; padding: 14px 22px; font-weight: 600">${V.t.android}</a>
      </div>
      <span style="font-size: 13px; color: #62656D; ${V.rv.cta}">${V.t.early}</span>
    </div>
    <div style="flex: 1 1 380px; min-width: 0; position: relative; height: 380px; max-width: 460px; margin: 0 auto">
      <div style="position: absolute; left: 0; top: 56px; z-index: ${V.zA}; ${V.rv.artA}">
        <button class="press" onClick=${V.swapCards} aria-label="Demo Kart" style="display: block; width: 280px; height: 176px; box-sizing: border-box; text-align: left; border: 0; cursor: pointer; font: inherit; background: linear-gradient(160deg, #2a2b30, #121316); color: #fff; border-radius: 20px; padding: 18px 20px; box-shadow: 0 24px 40px -18px rgba(22,23,27,0.5); transform: ${V.tfA}; transition: transform ${V.cardMs}ms cubic-bezier(.3,.75,.1,1)">
          <span style="display: flex; justify-content: space-between"><span style="font-weight: 600">Demo Kart<br/><span style="font-size: 12px; font-weight: 400; color: #B9BBC2">Demo Banka</span></span><span style="text-align: right; font-weight: 600">₺22.833<br/><span style="font-size: 12px; font-weight: 400; color: #FFC95C">5 gün</span></span></span>
          <span style="display: block; width: 40px; height: 30px; border-radius: 7px; background: #D9BC7C; margin-top: 18px"></span>
          <span style="display: block; font: 500 15px 'Geist Mono', monospace; letter-spacing: 0.12em; margin-top: 16px">•••• •••• •••• 4821</span>
        </button>
      </div>
      <div style="position: absolute; left: 118px; top: 150px; z-index: ${V.zB}; ${V.rv.artB}">
        <button class="press" onClick=${V.swapCards} aria-label="Seyahat" style="display: block; width: 280px; height: 176px; box-sizing: border-box; text-align: left; border: 0; cursor: pointer; font: inherit; background: linear-gradient(150deg, #2a5a4c, #153a31); color: #fff; border-radius: 20px; padding: 18px 20px; box-shadow: 0 24px 40px -18px rgba(22,23,27,0.5); transform: ${V.tfB}; transition: transform ${V.cardMs}ms cubic-bezier(.3,.75,.1,1)">
          <span style="display: flex; justify-content: space-between"><span style="font-weight: 600">Seyahat<br/><span style="font-size: 12px; font-weight: 400; color: #BFD8CF">Örnek Banka</span></span><span style="text-align: right; font-weight: 600">₺7.470<br/><span style="font-size: 12px; font-weight: 400; color: #FFC95C">Gecikti</span></span></span>
          <span style="display: block; width: 40px; height: 30px; border-radius: 7px; background: #D9BC7C; margin-top: 18px"></span>
          <span style="display: block; font: 500 15px 'Geist Mono', monospace; letter-spacing: 0.12em; margin-top: 16px">•••• •••• •••• 0937</span>
        </button>
      </div>
      <div style="position: absolute; left: 292px; top: 0; z-index: 4; ${V.rv.artC}">
        <div style="background: #fff; border: 1px solid #E4E5E9; border-radius: 18px; padding: 12px 14px; display: flex; align-items: center; gap: 10px; box-shadow: 0 14px 28px -16px rgba(22,23,27,0.35); font-size: 12px; line-height: 1.3">
          <svg width="40" height="40" viewBox="0 0 64 64" style="transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" stroke="#E4E5E9" stroke-width="8"/><circle cx="32" cy="32" r="26" fill="none" stroke="#865600" stroke-width="8" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${V.ringOff} style="transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) 700ms"/></svg>
          <span>Market<br/><b style="color: #865600">₺580 kaldı</b></span>
        </div>
      </div>
      <div style="position: absolute; left: 6px; top: 308px; z-index: 4; ${V.rv.artD}">
        <div style="background: #fff; border: 1px solid #E4E5E9; border-radius: 18px; padding: 12px 14px; display: flex; align-items: center; justify-content: space-between; gap: 18px; width: 290px; box-sizing: border-box; box-shadow: 0 14px 28px -16px rgba(22,23,27,0.35); font-size: 13px; line-height: 1.35"><span><b style="font-weight: 600">Seyahat son ödemesi geçti</b><br/><span style="color: #62656D; font-size: 12px">12 Kas · borç ₺7.470</span></span><span style="color: #2D5BE3; font-weight: 600">Öde</span></div>
      </div>
    </div>
  </section>

  <section aria-label="Melfi" style="position: relative; max-width: 1120px; margin: 0 auto; padding: 56px 24px 0">
    <div style="display: flex; gap: 8px; flex-wrap: wrap; align-items: center; padding: 0 4px 14px; font-size: 14px; color: #62656D; ${V.rv.chips}">
      <span style="margin-right: 4px">${V.t.tryIt}</span>
      ${V.chips.map((c) => html`
        <button class="press" onClick=${c.run} style="border: 1px solid #E4E5E9; background: #fff; border-radius: 10px; padding: 8px 12px; font: 500 13px 'Geist Mono', monospace; color: #16171B; cursor: pointer; min-height: 36px">${c.label}</button>
      `)}
      ${(V.hasEntries) ? html`
        <button class="press" onClick=${V.reset} style="border: 0; background: transparent; color: #2D5BE3; font: 600 14px Geist, sans-serif; cursor: pointer; padding: 8px 6px; min-height: 36px">${V.t.reset}</button>
      ` : null}
    </div>
    <div tabIndex="0" onKeyDown=${V.winKey} onClick=${V.stopAuto} aria-label="Melfi demo penceresi" style="position: relative; background: ${V.p.card}; border: 1px solid ${V.p.line}; border-radius: 22px; box-shadow: 0 30px 60px -30px rgba(22,23,27,0.32); padding: 12px; display: flex; gap: 12px; overflow: hidden; transition: background 300ms, border-color 300ms; color: ${V.p.text}">
      <div class="wide" style="width: 180px; flex: none; background: ${V.p.tray}; border-radius: 16px; padding: 16px 10px; display: flex; flex-direction: column; gap: 4px; font-size: 14px; color: ${V.p.ink2}; transition: background 300ms">
        <div style="background: ${V.p.inner}; border-radius: 12px; padding: 11px 12px; color: ${V.p.accent}; font-weight: 600">Özet</div>
        <div style="padding: 11px 12px">Hareketler</div><div style="padding: 11px 12px">Cüzdan</div><div style="padding: 11px 12px">Bütçe</div><div style="padding: 11px 12px">Tekrarlayanlar</div><div style="padding: 11px 12px">Ayarlar</div>
      </div>
      <div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 12px">
        <div style="display: flex; gap: 8px; align-items: stretch">
          <button type="button" class="press" onClick=${V.openPal} style="flex: 1; min-width: 0; height: 46px; box-sizing: border-box; border: 1px solid ${V.p.line}; background: ${V.p.card}; border-radius: 14px; display: flex; align-items: center; justify-content: space-between; padding: 0 14px; cursor: pointer; font: 400 15px Geist, sans-serif; color: ${V.p.muted}; transition: background 300ms"><span>Ara veya komut çalıştır</span><span class="wide" style="font: 500 12px 'Geist Mono', monospace; border: 1px solid ${V.p.line}; border-radius: 6px; padding: 3px 7px">⌘K</span></button>
          <button type="button" class="press" onClick=${V.toggleHidden} aria-label="Tutarları gizle / göster" aria-pressed=${V.hidden} style="width: 46px; border: 1px solid ${V.p.line}; background: ${V.p.card}; border-radius: 14px; cursor: pointer; color: ${V.p.text}; display: flex; align-items: center; justify-content: center; transition: background 300ms">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3" style="opacity: ${V.eyeOpen}; transition: opacity 250ms"/><path d="M3 3l18 18" style="opacity: ${V.eyeShut}; transition: opacity 250ms"/></svg>
          </button>
          <button type="button" class="press" onClick=${V.toggleDark} aria-label="Koyu / açık tema" aria-pressed=${V.dark} style="width: 46px; border: 1px solid ${V.p.line}; background: ${V.p.card}; border-radius: 14px; cursor: pointer; color: ${V.p.text}; display: flex; align-items: center; justify-content: center; transition: background 300ms">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5Z"/></svg>
          </button>
          <button type="button" class="press" onClick=${V.openQa} style="height: 46px; border: 0; background: ${V.p.accent}; color: ${V.p.onAccent}; border-radius: 14px; padding: 0 14px; display: flex; align-items: center; gap: 8px; font: 600 14px Geist, sans-serif; cursor: pointer; transition: background 300ms">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg><span class="wide">Gider ekle</span><span class="wide" style="font: 500 11px 'Geist Mono', monospace; border: 1px solid currentColor; border-radius: 5px; padding: 2px 6px; opacity: 0.75">N</span>
          </button>
        </div>
        <div style="display: flex; gap: 12px; flex-wrap: wrap">
          <div style="flex: 3 1 340px; min-width: 0; display: flex; flex-direction: column; gap: 12px">
            <div style="background: ${V.p.card}; border: 1px solid ${V.p.line}; border-radius: 18px; padding: 20px; display: flex; flex-direction: column; gap: 12px; transition: background 300ms, border-color 300ms; ${V.rv.tA}">
              <div style="font-size: 13px; color: ${V.p.muted}">Bu ay kalan</div>
              <div style="display: flex; align-items: baseline; font-size: 46px; font-weight: 600; letter-spacing: -0.03em; line-height: 1">
                <span>₺</span>
                <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
                  ${V.leftDigits.map((g) => html`
                    ${(g.d) ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style="display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms">${V.stackTxt}</span></span>` : null}
                    ${(g.s) ? html`<span>${g.ch}</span>` : null}
                  `)}
                </span>
              </div>
              <div style="display: flex; gap: 16px; flex-wrap: wrap; font-size: 13px; color: ${V.p.muted}">
                <span>Gelen <b style="color: ${V.p.text}">${V.inc}</b></span>
                <span>Giden <b style="color: ${V.p.text}">${V.outc}</b></span>
                <span style="color: ${V.p.dangerInk}">${V.vs}</span>
              </div>
              <div style="display: flex; justify-content: space-between; align-items: center; gap: 12px; padding-top: 4px">
                <span style="font-size: 13px; color: ${V.p.muted}">Günlük harcama</span>
                <div role="group" aria-label="Grafik türü" style="position: relative; display: flex; background: ${V.p.tray}; border-radius: 12px; padding: 3px; transition: background 300ms">
                  <div style="position: absolute; top: 3px; left: 3px; width: 82px; height: 30px; border-radius: 9px; background: ${V.p.inner}; transform: translateX(${V.modeX}); transition: transform 300ms cubic-bezier(.32,.72,0,1), background 300ms"></div>
                  <button type="button" class="press" onClick=${V.setDaily} aria-pressed=${V.isDaily} style="position: relative; width: 82px; height: 30px; border: 0; background: transparent; font: 600 13px Geist, sans-serif; color: ${V.p.text}; cursor: pointer">Günlük</button>
                  <button type="button" class="press" onClick=${V.setCum} aria-pressed=${V.isCum} style="position: relative; width: 82px; height: 30px; border: 0; background: transparent; font: 600 13px Geist, sans-serif; color: ${V.p.text}; cursor: pointer">Birikimli</button>
                </div>
              </div>
              <div style="display: flex; align-items: flex-end; gap: 4px; height: 58px">
                ${V.bars.map((b) => html`
                  <div style="flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 3px; transition: height 800ms ${V.spring} ${b.delay}ms, background 300ms"></div>
                `)}
              </div>
            </div>
            <div style="display: flex; gap: 12px; flex-wrap: wrap">
              <div style="flex: 1 1 260px; min-width: 0; background: ${V.p.tray}; border-radius: 18px; padding: 16px; transition: background 300ms; ${V.rv.tB}">
                <div style="font-size: 13px; color: ${V.p.muted}; padding-bottom: 10px">Bütçe</div>
                <div style="display: flex; justify-content: space-between; gap: 6px">
                  ${V.rings.map((r) => html`
                    <div style="flex: 1; min-width: 0; text-align: center; font-size: 12px">
                      <svg width="64" height="64" viewBox="0 0 64 64" style="display: block; margin: 0 auto 6px; transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" stroke=${V.p.track} stroke-width="7" style="transition: stroke 300ms"/><circle cx="32" cy="32" r="26" fill="none" stroke=${r.color} stroke-width="7" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${r.off} style="transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) ${r.delay}ms, stroke 300ms"/></svg>
                      <div>${r.name}</div><div style="color: ${r.ink}; font-weight: 600">${r.label}</div>
                    </div>
                  `)}
                </div>
              </div>
              <div style="flex: 1 1 220px; min-width: 0; background: ${V.p.tray}; border-radius: 18px; padding: 16px; transition: background 300ms; ${V.rv.tC}">
                <div style="font-size: 13px; color: ${V.p.muted}; padding-bottom: 10px">Bugün</div>
                <div style="display: flex; flex-direction: column">
                  ${V.rows.map((e) => html`
                    <div style="overflow: hidden; max-height: ${e.maxH}px; opacity: ${e.op}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms">
                      <div style="background: ${V.p.inner}; border-radius: 14px; padding: 10px 14px; margin-bottom: 6px; display: flex; justify-content: space-between; align-items: center; gap: 8px; font-size: 14px; transition: background 300ms"><span>${e.name}<br/><span style="font-size: 12px; color: ${V.p.muted}">${e.sub}</span></span><b>${e.amount}</b></div>
                    </div>
                  `)}
                </div>
              </div>
            </div>
          </div>
          <div style="flex: 2 1 230px; min-width: 0; align-self: flex-start; background: ${V.p.tray}; border-radius: 18px; padding: 18px; display: flex; flex-direction: column; gap: 10px; transition: background 300ms; ${V.rv.tD}">
            <div style="font-size: 13px; color: ${V.p.muted}">Hesaplarda</div>
            <div style="display: flex; align-items: baseline; font-size: 30px; font-weight: 600; letter-spacing: -0.02em; line-height: 1">
              <span>₺</span>
              <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
                ${V.acctDigits.map((g) => html`
                  ${(g.d) ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style="display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms">${V.stackTxt}</span></span>` : null}
                  ${(g.s) ? html`<span>${g.ch}</span>` : null}
                `)}
              </span>
            </div>
            <div style="height: 8px; background: ${V.p.track}; border-radius: 4px; overflow: hidden; transition: background 300ms"><div style="height: 8px; background: ${V.p.accent}; border-radius: 4px; transform-origin: left; transform: scaleX(${V.acctBar}); transition: transform 700ms cubic-bezier(.45,0,.1,1) 500ms, background 300ms"></div></div>
            <div style="background: ${V.p.inner}; border-radius: 14px; padding: 12px 14px; display: flex; flex-direction: column; gap: 8px; font-size: 14px; transition: background 300ms">
              <div style="display: flex; justify-content: space-between"><span style="color: ${V.p.muted}">Maaş hesabı</span><b>${V.maas}</b></div>
              <div style="display: flex; justify-content: space-between"><span style="color: ${V.p.muted}">Nakit</span><b>${V.nakit}</b></div>
            </div>
          </div>
        </div>
      </div>

      <div style="position: absolute; left: 0; right: 0; bottom: 14px; display: flex; justify-content: center; pointer-events: none; z-index: 6">
        <div style="overflow: hidden; max-height: ${V.toastH}px; opacity: ${V.toastOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms; pointer-events: auto">
          <div style="background: #16171B; color: #fff; border-radius: 14px; padding: 8px 8px 8px 16px; display: flex; align-items: center; gap: 14px; font-size: 14px; margin-bottom: 4px; box-shadow: 0 10px 24px rgba(0,0,0,0.25)"><span>${V.toastText}</span><button type="button" class="press" onClick=${V.undo} style="border: 0; background: transparent; color: #7D9BFF; font: 600 13px Geist, sans-serif; cursor: pointer; padding: 8px 10px; min-height: 40px">Geri al</button></div>
        </div>
      </div>

      <div onClick=${V.closeAll} style="position: absolute; inset: 0; z-index: 8; background: rgba(0,0,0,0.45); opacity: ${V.scrimOp}; pointer-events: ${V.scrimPe}; transition: opacity ${V.scrimMs}ms ease-out"></div>

      <div role="dialog" aria-label="Gider ekle" style="position: absolute; left: 0; right: 0; margin: 0 auto; top: 64px; z-index: 9; width: min(580px, 92%); box-sizing: border-box; background: ${V.p.card}; color: ${V.p.text}; border: 1px solid ${V.p.line}; border-radius: 20px; box-shadow: 0 30px 60px -20px rgba(0,0,0,0.5); padding: 18px; opacity: ${V.qaOp}; transform: ${V.qaTf}; visibility: ${V.qaVis}; pointer-events: ${V.qaPe}; transition: opacity ${V.panMs}ms ease-out, transform ${V.panMs}ms cubic-bezier(.3,.75,.1,1), visibility 0s linear ${V.qaVd}ms, background 300ms">
        <div style="font-size: 13px; color: ${V.p.muted}; padding-bottom: 10px">Gider ekle</div>
        <form onSubmit=${V.submit} style="margin: 0">
          <div style="position: relative; height: 34px">
            <div aria-hidden="true" style="position: absolute; inset: 0; white-space: pre; font: 400 20px/34px Geist, sans-serif; overflow: hidden; pointer-events: none">
              ${V.segs.map((sg) => html`<span style="background: ${sg.bg}; color: ${sg.ink}; box-shadow: 0 0 0 2px ${sg.bg}; border-radius: 4px">${sg.text}</span>`)}
            </div>
            <input id="qa-input" class="qa" type="text" value=${V.qaText} onInput=${V.onQa} onKeyDown=${V.qaKey} placeholder="450 migros seyahat 3 taksit dün" autoComplete="off" aria-label="Gider" style="position: absolute; inset: 0; width: 100%; box-sizing: border-box; border: 0; outline: 0; padding: 0; background: transparent; font: 400 20px/34px Geist, sans-serif; color: transparent; caret-color: ${V.p.text}"/>
          </div>
          <div style="display: flex; gap: 8px; flex-wrap: wrap; margin-top: 14px; min-height: 34px">
            ${V.qaChips.map((c) => html`<span style="background: ${c.bg}; color: ${c.ink}; border-radius: 10px; padding: 7px 11px; font-size: 13px; font-weight: 600; transition: background 250ms, color 250ms">${c.label}</span>`)}
          </div>
          <div style="display: flex; justify-content: space-between; align-items: center; margin-top: 16px; padding-top: 14px; border-top: 1px solid ${V.p.line}">
            <span style="font-size: 12px; color: ${V.p.muted}">Enter ile ekle · Esc kapat</span>
            <button type="submit" class="press" style="border: 0; border-radius: 12px; padding: 11px 20px; font: 600 14px Geist, sans-serif; cursor: pointer; background: ${V.addBg}; color: ${V.addInk}; transition: background 250ms, color 250ms">Ekle</button>
          </div>
        </form>
      </div>

      <div role="dialog" aria-label="Komut paleti" style="position: absolute; left: 0; right: 0; margin: 0 auto; top: 64px; z-index: 9; width: min(520px, 92%); box-sizing: border-box; background: ${V.p.card}; color: ${V.p.text}; border: 1px solid ${V.p.line}; border-radius: 20px; box-shadow: 0 30px 60px -20px rgba(0,0,0,0.5); padding: 10px; opacity: ${V.palOp}; transform: ${V.palTf}; visibility: ${V.palVis}; pointer-events: ${V.palPe}; transition: opacity ${V.panMs}ms ease-out, transform ${V.panMs}ms cubic-bezier(.3,.75,.1,1), visibility 0s linear ${V.palVd}ms, background 300ms">
        <input id="pal-input" class="qa" type="text" value=${V.palText} onInput=${V.onPal} onKeyDown=${V.palKey} placeholder="Komut ara" autoComplete="off" aria-label="Komut ara" style="width: 100%; box-sizing: border-box; height: 46px; border: 0; outline: 0; background: transparent; padding: 0 12px; font: 400 17px Geist, sans-serif; color: ${V.p.text}; border-bottom: 1px solid ${V.p.line}"/>
        <div style="padding-top: 8px; display: flex; flex-direction: column; gap: 2px">
          ${V.cmds.map((c) => html`
            <button type="button" onClick=${c.run} style="display: flex; justify-content: space-between; align-items: center; width: 100%; border: 0; background: ${c.bg}; color: ${V.p.text}; border-radius: 12px; padding: 0 12px; min-height: 44px; cursor: pointer; font: 400 15px Geist, sans-serif; text-align: left; transition: background 150ms"><span>${c.label}</span><span style="font: 500 12px 'Geist Mono', monospace; color: ${V.p.muted}">${c.key}</span></button>
          `)}
        </div>
      </div>
    </div>
    <p style="margin: 14px 4px 0; font-size: 13px; color: #62656D">${V.note}</p>
  </section>
</div>

<section data-reveal="why" data-day="1" style="max-width: 760px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 18px">
  <h2 style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.whyA}">${V.t.whyH}</h2>
  <p style="margin: 0; font-size: 22px; line-height: 1.55; color: #3E4048; border: 1px dashed #B4B7BF; border-radius: 16px; padding: 20px; ${V.rv.whyB}">${V.t.why}</p>
</section>

<section data-reveal="how" data-day="4" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 36px">
  <h2 style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; max-width: 20ch; ${V.rv.how0}">${V.t.howH}</h2>
  <div style="display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 32px">
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how1}">
      <div style="height: 150px; background: #F3F4F6; border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 10px; padding: 0 20px">
        <div style="background: #fff; border: 1px solid #2D5BE3; border-radius: 12px; padding: 12px 14px; font-size: 15px; white-space: nowrap; overflow: hidden"><span style="background: #E9EEFC; color: #2D5BE3; border-radius: 4px; box-shadow: 0 0 0 2px #E9EEFC">450</span> <span style="background: #FFF3D6; color: #865600; border-radius: 4px; box-shadow: 0 0 0 2px #FFF3D6">migros</span> <span style="background: #E8F6EE; color: #0F7A47; border-radius: 4px; box-shadow: 0 0 0 2px #E8F6EE">seyahat</span> <span style="background: #F3F4F6; color: #3E4048; border-radius: 4px; box-shadow: 0 0 0 2px #F3F4F6">3 taksit</span></div>
        <div style="display: flex; gap: 6px; font-size: 12px; font-weight: 600"><span style="background: #E9EEFC; color: #2D5BE3; border-radius: 8px; padding: 5px 9px">₺450</span><span style="background: #FFF3D6; color: #865600; border-radius: 8px; padding: 5px 9px">Market</span><span style="background: #E8F6EE; color: #0F7A47; border-radius: 8px; padding: 5px 9px">Seyahat</span><span style="background: #fff; color: #3E4048; border-radius: 8px; padding: 5px 9px">3 taksit</span></div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s1h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: #62656D">${V.t.s1}</p>
    </div>
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how2}">
      <div style="height: 150px; background: #F3F4F6; border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 8px; padding: 0 24px; font-size: 14px">
        <div style="background: #fff; border-radius: 12px; padding: 12px 14px; display: flex; justify-content: space-between"><span>Maaş hesabı</span><b>₺76.765</b></div>
        <div style="background: #fff; border-radius: 12px; padding: 12px 14px; display: flex; justify-content: space-between"><span>Demo Kart · borç</span><b>₺22.833</b></div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s2h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: #62656D">${V.t.s2}</p>
    </div>
    <div style="display: flex; flex-direction: column; gap: 14px; ${V.rv.how3}">
      <div style="height: 150px; background: #F3F4F6; border-radius: 22px; display: flex; flex-direction: column; justify-content: center; gap: 6px; padding: 0 24px">
        <div style="font-size: 13px; color: #62656D">Bu ay kalan</div>
        <div style="font-size: 38px; font-weight: 600; letter-spacing: -0.03em">₺20.157</div>
        <div style="font-size: 13px; color: #B4262C">Ekim'in 25'ine göre −₺1.453</div>
      </div>
      <h3 style="margin: 0; font-size: 19px; font-weight: 600">${V.t.s3h}</h3>
      <p style="margin: 0; font-size: 15px; line-height: 1.6; color: #62656D">${V.t.s3}</p>
    </div>
  </div>
</section>

<section data-reveal="tak" data-day="15" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 32px">
  <div style="display: flex; gap: 48px; flex-wrap: wrap; align-items: flex-start">
    <div style="flex: 1 1 300px; min-width: 0; max-width: 420px; display: flex; flex-direction: column; gap: 16px">
      <h2 style="margin: 0; font-size: 40px; line-height: 1.08; letter-spacing: -0.035em; font-weight: 600; ${V.rv.tk0}">${V.t.tkH}</h2>
      <p style="margin: 0; font-size: 17px; line-height: 1.6; color: #62656D; ${V.rv.tk0}">${V.t.tk}</p>
    </div>
    <div style="flex: 2 1 540px; min-width: 0; background: #fff; border: 1px solid #E4E5E9; border-radius: 24px; padding: 24px; display: flex; flex-direction: column; gap: 20px; box-shadow: 0 24px 48px -32px rgba(22,23,27,0.3); ${V.rv.tk1}">
      <div style="display: flex; gap: 20px; flex-wrap: wrap">
        <label style="flex: 1 1 200px; min-width: 0; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: #62656D">
          <span style="display: flex; justify-content: space-between"><span>${V.t.tkBuy}</span><b style="color: #16171B; font-family: 'Geist Mono', monospace">${V.tkBuyText}</b></span>
          <input type="range" min="1" max="30" step="1" value=${V.tkBuy} onInput=${V.onBuy} aria-label=${V.t.tkBuy}/>
        </label>
        <label style="flex: 1 1 200px; min-width: 0; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: #62656D">
          <span style="display: flex; justify-content: space-between"><span>${V.t.tkCut}</span><b style="color: #2D5BE3; font-family: 'Geist Mono', monospace">${V.tkCutText}</b></span>
          <input type="range" min="1" max="31" step="1" value=${V.tkCut} onInput=${V.onCut} aria-label=${V.t.tkCut}/>
        </label>
        <div style="flex: 0 0 auto; display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: #62656D">
          <span>${V.t.tkCount}</span>
          <div role="group" aria-label=${V.t.tkCount} style="position: relative; display: flex; background: #F3F4F6; border-radius: 12px; padding: 3px">
            <div style="position: absolute; top: 3px; left: 3px; width: 48px; height: 34px; border-radius: 9px; background: #fff; transform: translateX(${V.tkPillX}); transition: transform 300ms cubic-bezier(.32,.72,0,1)"></div>
            ${V.tkCounts.map((c) => html`<button type="button" class="press" onClick=${c.run} aria-pressed=${c.on} style="position: relative; width: 48px; height: 34px; border: 0; background: transparent; border-radius: 9px; font: 600 14px Geist, sans-serif; color: #16171B; cursor: pointer">${c.label}</button>`)}
          </div>
        </div>
      </div>
      <div style="display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 8px">
        ${V.tkCols.map((c) => html`
          <div style="min-width: 0; display: flex; flex-direction: column; gap: 8px">
            <div style="font-size: 13px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">${c.name}</div>
            <div aria-hidden="true" style="position: relative; height: 14px">
              <div style="position: absolute; left: 0; right: 0; top: 6px; height: 2px; background: #E4E5E9; border-radius: 1px"></div>
              <div style="position: absolute; top: 0; width: 2px; height: 14px; margin-left: -1px; background: #2D5BE3; border-radius: 1px; left: ${c.cx}%; transition: left ${V.scrubMs}ms cubic-bezier(.3,.75,.1,1)"></div>
              <div style="position: absolute; top: 2px; width: 10px; height: 10px; box-sizing: border-box; margin-left: -5px; border: 2px solid #16171B; border-radius: 50%; background: #fff; left: ${c.bx}%; opacity: ${c.bo}; transition: left ${V.scrubMs}ms cubic-bezier(.3,.75,.1,1)"></div>
            </div>
            <div class="wide" style="font: 500 11px 'Geist Mono', monospace; color: #62656D; white-space: nowrap">${c.cutText}</div>
            <div style="height: 58px; box-sizing: border-box; border-radius: 12px; display: flex; flex-direction: column; justify-content: center; align-items: center; gap: 2px; font-size: 14px; font-weight: 600; background: ${c.bg}; color: ${c.ink}; border: 1px dashed ${c.bd}; transform: ${c.tf}; transition: background 450ms cubic-bezier(.3,.75,.1,1), border-color 450ms, transform 450ms cubic-bezier(.3,.75,.1,1)">
              <span>${c.amt}</span><span style="font-size: 11px; font-weight: 500">${c.sub}</span>
            </div>
          </div>
        `)}
      </div>
      <div style="display: flex; flex-direction: column; gap: 4px; font-size: 14px; line-height: 1.5">
        <span style="color: #16171B; font-weight: 600">${V.tkNote1}</span>
        <span style="color: #62656D">${V.tkNote2}</span>
      </div>
    </div>
  </div>
</section>

<section data-reveal="more" data-day="24" style="max-width: 1120px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 32px">
  <h2 style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.m0}">${V.t.moreH}</h2>
  <div style="display: flex; flex-wrap: wrap; gap: 16px">
    <div style="flex: 2 1 520px; min-width: 0; background: #F3F4F6; border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 18px; ${V.rv.m1}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f1h}</h3><p style="margin: 0; font-size: 15px; color: #62656D; line-height: 1.55">${V.t.f1}</p></div>
      <div style="background: #fff; border-radius: 14px; padding: 18px">
        <div style="display: flex; justify-content: space-between; font-size: 14px"><span>Telefon</span><span><b>₺2.000</b> / ay</span></div>
        <div style="display: grid; grid-template-columns: repeat(6, minmax(0, 1fr)); gap: 4px; margin: 12px 0 8px">
          ${V.segsI.map((s) => html`<div style="height: 8px; background: #E4E5E9; border-radius: 4px; overflow: hidden"><div style="height: 8px; background: #16171B; transform-origin: left; transform: scaleX(${s.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${s.delay}ms"></div></div>`)}
        </div>
        <div style="display: flex; justify-content: space-between; align-items: center; gap: 12px; flex-wrap: wrap">
          <span style="font-size: 12px; color: #62656D">${V.instText}</span>
          <button class="press" onClick=${V.payInst} style="border: 1px solid #E4E5E9; background: #fff; border-radius: 12px; padding: 10px 14px; font: 600 13px Geist, sans-serif; cursor: pointer; min-height: 40px">${V.instBtn}</button>
        </div>
      </div>
    </div>
    <div style="flex: 1 1 300px; min-width: 0; background: #E9EEFC; border-radius: 22px; padding: 28px; display: flex; flex-direction: column; justify-content: space-between; gap: 18px; ${V.rv.m2}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f2h}</h3><p style="margin: 0; font-size: 15px; color: #3E4048; line-height: 1.55">${V.t.f2}</p></div>
      <div>
        <div style="overflow: hidden; max-height: ${V.recH}px; opacity: ${V.recOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out">
          <div style="background: #fff; border-radius: 14px; padding: 12px 14px; display: flex; justify-content: space-between; align-items: center; font-size: 14px"><span>Elektrik<br/><span style="font-size: 12px; color: #62656D">25 Kas · ₺910</span></span><button class="press" onClick=${V.confirmRec} style="border: 0; background: #2D5BE3; color: #fff; border-radius: 10px; padding: 10px 14px; font: 600 13px Geist, sans-serif; cursor: pointer; min-height: 40px">Onayla</button></div>
        </div>
        <div style="overflow: hidden; max-height: ${V.rtH}px; opacity: ${V.rtOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms">
          <div style="background: #16171B; color: #fff; border-radius: 14px; padding: 12px 14px; display: flex; justify-content: space-between; align-items: center; font-size: 14px"><span>Elektrik onaylandı</span><button class="press" onClick=${V.undoRec} style="border: 0; background: transparent; color: #7D9BFF; font: 600 13px Geist, sans-serif; cursor: pointer; padding: 8px; min-height: 40px">Geri al</button></div>
        </div>
      </div>
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid #E4E5E9; border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m3}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f3h}</h3><p style="margin: 0; font-size: 15px; color: #62656D; line-height: 1.55">${V.t.f3}</p></div>
      ${V.meters.map((m) => html`
        <div style="font-size: 13px"><div style="display: flex; justify-content: space-between; padding-bottom: 5px"><span>${m.name}</span><b style="color: ${m.ink}">${m.text}</b></div><div style="height: 7px; background: #E4E5E9; border-radius: 4px; overflow: hidden"><div style="height: 7px; background: ${m.color}; transform-origin: left; transform: scaleX(${m.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${m.delay}ms"></div></div></div>
      `)}
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid #E4E5E9; border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m4}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f4h}</h3><p style="margin: 0; font-size: 15px; color: #62656D; line-height: 1.55">${V.t.f4}</p></div>
      ${V.debts.map((m) => html`
        <div style="font-size: 13px"><div style="display: flex; justify-content: space-between; padding-bottom: 5px"><span>${m.name}</span><b>${m.text}</b></div><div style="height: 7px; background: #E4E5E9; border-radius: 4px; overflow: hidden"><div style="height: 7px; background: #16171B; transform-origin: left; transform: scaleX(${m.v}); transition: transform 700ms cubic-bezier(.45,0,.1,1) ${m.delay}ms"></div></div></div>
      `)}
    </div>
    <div style="flex: 1 1 300px; min-width: 0; border: 1px solid #E4E5E9; border-radius: 22px; padding: 28px; display: flex; flex-direction: column; gap: 14px; ${V.rv.m5}">
      <div><h3 style="margin: 0 0 6px; font-size: 19px">${V.t.f5h}</h3><p style="margin: 0; font-size: 15px; color: #62656D; line-height: 1.55">${V.t.f5}</p></div>
      <div style="background: #F3F4F6; border-radius: 12px; padding: 12px 14px; font: 500 12px/1.7 'Geist Mono', monospace; color: #3E4048">Kasım 2026<br/>Gelen  ₺48.500<br/>Giden  ₺28.343<br/>Kalan  ₺20.157</div>
    </div>
  </div>
</section>

<section data-reveal="phone" data-day="25" style="max-width: 1120px; margin: 128px auto 0; padding: 0 24px">
  <div style="background-color: #E9EEFC; background-image: radial-gradient(circle,#C9D5F7 1.3px,transparent 1.4px); background-size: 22px 22px; border-radius: 32px; padding: 64px 40px; display: flex; gap: 56px; flex-wrap: wrap; align-items: center; justify-content: center">
    <div style="flex: 1 1 340px; min-width: 0; display: flex; flex-direction: column; gap: 18px; ${V.rv.phA}">
      <h2 style="margin: 0; font-size: 40px; line-height: 1.1; letter-spacing: -0.03em; font-weight: 600">${V.t.phoneH}</h2>
      <p style="margin: 0; font-size: 17px; line-height: 1.6; color: #3E4048">${V.t.phone}</p>
      <p style="margin: 0; font-size: 14px; color: #2D5BE3; font-weight: 600">${V.t.phoneHint}</p>
    </div>
    <div style="width: 306px; flex: none; ${V.rv.phB}">
      <div style="padding: 9px; background: #16171B; border-radius: 42px; box-shadow: 0 30px 50px -24px rgba(22,23,27,0.55)">
        <div style="position: relative; height: 548px; background: #FCFCFD; border-radius: 34px; overflow: hidden; font-size: 12px; color: #16171B">
          <div style="padding: 16px 16px 0; display: flex; flex-direction: column; gap: 8px">
            <div style="display: flex; justify-content: space-between; align-items: center; height: 34px; font-size: 16px; font-weight: 600; ${V.ph.h}"><span>Kasım 2026 ⌄</span><span style="width: 32px; height: 32px; border: 1px solid #E4E5E9; border-radius: 10px; background: #fff"></span></div>
            <div style="background: #fff; border: 1px solid #E4E5E9; border-radius: 16px; padding: 14px; display: flex; flex-direction: column; gap: 8px; ${V.ph.a}">
              <div style="color: #62656D">Bu ay kalan</div>
              <div style="display: flex; align-items: baseline; font-size: 34px; font-weight: 600; letter-spacing: -0.03em; line-height: 1">
                <span>₺</span>
                <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
                  ${V.phDigits.map((g) => html`
                    ${(g.d) ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style="display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms">${V.stackTxt}</span></span>` : null}
                    ${(g.s) ? html`<span>${g.ch}</span>` : null}
                  `)}
                </span>
              </div>
              <div style="display: flex; align-items: flex-end; gap: 3px; height: 40px">
                ${V.phBars.map((b) => html`<div style="flex: 1; height: ${b.h}px; background: ${b.c}; border-radius: 2px; transition: height 800ms ${V.spring} ${b.delay}ms"></div>`)}
              </div>
            </div>
            <div style="display: flex; gap: 8px; ${V.ph.b}">
              <button type="button" class="press" onClick=${V.phOpen} style="flex: 1; height: 42px; border: 0; border-radius: 13px; background: #2D5BE3; color: #fff; font: 600 14px Geist, sans-serif; cursor: pointer">+ Gider ekle</button>
              <button type="button" class="press" style="flex: 1; height: 42px; border: 1px solid #E4E5E9; border-radius: 13px; background: #fff; color: #16171B; font: 600 14px Geist, sans-serif">Gelir</button>
            </div>
            <div style="background: #E9EEFC; border-radius: 16px; padding: 12px 14px; ${V.ph.c}">
              <div style="overflow: hidden; max-height: ${V.phRecH}px; opacity: ${V.phRecOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 250ms ease-out">
                <div style="color: #62656D; padding-bottom: 6px">Onay bekleyenler</div>
                <div style="display: flex; justify-content: space-between; align-items: center; font-size: 13px"><span><b style="font-weight: 600">Elektrik</b><br/><span style="color: #62656D">25 Kas · ₺910</span></span><button type="button" class="press" onClick=${V.phConfirm} style="border: 0; background: #fff; color: #2D5BE3; border-radius: 10px; padding: 0 14px; height: 36px; font: 600 12px Geist, sans-serif; cursor: pointer">Onayla</button></div>
              </div>
              <div style="overflow: hidden; max-height: ${V.phDoneH}px; opacity: ${V.phDoneOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms; color: #3E4048; font-size: 13px">Elektrik onaylandı</div>
            </div>
            <div style="display: flex; gap: 8px">
              <div style="flex: 1; background: #F3F4F6; border-radius: 16px; padding: 12px; ${V.ph.d}">
                <div style="color: #62656D">Hesaplarda</div>
                <div style="font-size: 20px; font-weight: 600; letter-spacing: -0.02em; padding-top: 4px">${V.phAcct}</div>
                <div style="height: 6px; background: #E4E5E9; border-radius: 3px; overflow: hidden; margin-top: 8px"><div style="height: 6px; background: #2D5BE3; transform-origin: left; transform: scaleX(${V.phBar}); transition: transform 700ms cubic-bezier(.45,0,.1,1) 450ms"></div></div>
              </div>
              <div style="flex: 1; background: #F3F4F6; border-radius: 16px; padding: 12px; ${V.ph.e}">
                <div style="color: #62656D; padding-bottom: 6px">Bütçe</div>
                <div style="display: flex; gap: 6px; justify-content: center">
                  ${V.phRings.map((r) => html`<svg width="34" height="34" viewBox="0 0 64 64" style="transform: rotate(-90deg)" aria-hidden="true"><circle cx="32" cy="32" r="26" fill="none" stroke="#E4E5E9" stroke-width="9"/><circle cx="32" cy="32" r="26" fill="none" stroke=${r.color} stroke-width="9" stroke-linecap="round" stroke-dasharray="163.4" stroke-dashoffset=${r.off} style="transition: stroke-dashoffset 700ms cubic-bezier(.45,0,.1,1) ${r.delay}ms"/></svg>`)}
                </div>
              </div>
            </div>
          </div>
          <div style="position: absolute; left: 0; right: 0; bottom: 0; height: 58px; background: #fff; border-top: 1px solid #E4E5E9; display: flex; justify-content: space-around; align-items: center; font-size: 11px; color: #62656D">
            <button type="button" class="press" onClick=${V.phReplay} aria-label="Özet" style="border: 0; background: #E9EEFC; color: #2D5BE3; font: 600 11px Geist, sans-serif; border-radius: 14px; padding: 8px 16px; cursor: pointer">Özet</button><span>Hareketler</span><span>Cüzdan</span><span>Bütçe</span>
          </div>
          <div onClick=${V.phClose} style="position: absolute; inset: 0; background: rgba(0,0,0,0.4); opacity: ${V.phScrimOp}; pointer-events: ${V.phScrimPe}; transition: opacity 300ms ease-out"></div>
          <div role="dialog" aria-label="Gider ekle" style="position: absolute; left: 0; right: 0; bottom: 0; background: #fff; border-radius: 26px 26px 0 0; padding: 12px 16px 18px; transform: translateY(${V.phSheetY}); transition: transform ${V.phSheetMs}ms cubic-bezier(.32,.72,0,1); box-shadow: 0 -10px 30px rgba(0,0,0,0.12)">
            <div style="width: 36px; height: 4px; border-radius: 2px; background: #D3D6DE; margin: 0 auto 12px"></div>
            <div style="font-size: 15px; font-weight: 600">Gider ekle</div>
            <div style="display: flex; align-items: baseline; font-size: 40px; font-weight: 600; letter-spacing: -0.03em; line-height: 1; padding: 12px 0 10px">
              <span>₺</span>
              <span style="display: inline-flex; flex-direction: row-reverse; line-height: 1">
                ${V.sheetDigits.map((g) => html`
                  ${(g.d) ? html`<span style="display: inline-block; width: 0.62em; height: 1em; overflow: hidden; text-align: center"><span style="display: block; white-space: pre; line-height: 1em; transform: translateY(${g.y}); transition: transform ${V.rollMs}ms cubic-bezier(.45,0,.1,1) ${g.delay}ms">${V.stackTxt}</span></span>` : null}
                  ${(g.s) ? html`<span>${g.ch}</span>` : null}
                `)}
              </span>
            </div>
            <div style="display: flex; gap: 6px; padding-bottom: 8px">
              ${V.amtChips.map((c) => html`<button type="button" class="press" onClick=${c.run} style="flex: 1; height: 38px; border: 0; border-radius: 11px; background: ${c.bg}; color: ${c.ink}; font: 600 13px Geist, sans-serif; cursor: pointer; transition: background 200ms, color 200ms">${c.label}</button>`)}
            </div>
            <div style="display: flex; gap: 6px; padding-bottom: 14px">
              ${V.catChips.map((c) => html`<button type="button" class="press" onClick=${c.run} style="flex: 1; height: 38px; border: 0; border-radius: 11px; background: ${c.bg}; color: ${c.ink}; font: 600 13px Geist, sans-serif; cursor: pointer; transition: background 200ms, color 200ms">${c.label}</button>`)}
            </div>
            <button type="button" class="press" onClick=${V.phSave} style="width: 100%; height: 46px; border: 0; border-radius: 14px; background: #2D5BE3; color: #fff; font: 600 15px Geist, sans-serif; cursor: pointer">Kaydet</button>
          </div>
        </div>
      </div>
    </div>
  </div>
</section>

<section data-reveal="log" data-day="28" style="max-width: 760px; margin: 0 auto; padding: 128px 24px 0; display: flex; flex-direction: column; gap: 22px">
  <h2 style="margin: 0; font-size: 36px; letter-spacing: -0.03em; font-weight: 600; ${V.rv.log0}">${V.t.logH}</h2>
  <div style="border-top: 1px solid #E4E5E9; padding-top: 22px; display: flex; gap: 32px; flex-wrap: wrap; ${V.rv.log1}">
    <div style="flex: 0 0 140px"><div style="font-size: 20px; font-weight: 600">v0.1.0</div><div style="font-size: 13px; color: #62656D">${V.t.date}</div></div>
    <div style="flex: 1 1 360px; min-width: 0">
      <ul style="margin: 0; padding-left: 18px; font-size: 15px; line-height: 1.9; color: #3E4048">
        <li>${V.t.l1}</li><li>${V.t.l2}</li><li>${V.t.l3}</li><li>${V.t.l4}</li>
      </ul>
      <div style="overflow: hidden; max-height: ${V.logH}px; opacity: ${V.logOp}; transition: max-height 450ms cubic-bezier(.3,.75,.1,1), opacity 350ms ease-out 80ms">
        <ul style="margin: 0; padding-left: 18px; font-size: 15px; line-height: 1.9; color: #3E4048">
          <li>${V.t.x1}</li><li>${V.t.x2}</li><li>${V.t.x3}</li><li>${V.t.x4}</li>
        </ul>
      </div>
      <button class="press" onClick=${V.toggleLog} aria-expanded=${V.logOpen} style="margin-top: 10px; border: 0; background: transparent; color: #2D5BE3; font: 600 15px Geist, sans-serif; cursor: pointer; padding: 10px 0; min-height: 44px">${V.logBtn}</button>
    </div>
  </div>
  <a href="https://github.com/melik-droid/Melfi/releases" style="font-weight: 600; padding: 8px 0; ${V.rv.log2}">${V.t.allLog}</a>
</section>

<section data-reveal="end" data-day="30" style="max-width: 1120px; margin: 128px auto 0; padding: 0 24px 96px">
  <div style="position: relative; overflow: hidden; background: #16171B; color: #EDEEF1; border-radius: 32px; padding: 88px 40px; display: flex; flex-direction: column; gap: 28px; align-items: flex-start">
    <svg width="520" height="520" viewBox="7.5 8 241 241" aria-hidden="true" style="position: absolute; right: -90px; bottom: -150px"><path fill="#1F2127" d="M83 232V143.44L201.44 25H217V232H195V62.56L105 152.56V232ZM39 232V25H54.56L121.64 92.08L106.08 107.64L61 62.56V232ZM149.92 120.36L173 143.44V232H151V152.56L134.36 135.92Z"/></svg>
    <h2 style="position: relative; margin: 0; font-size: clamp(34px, 5vw, 60px); line-height: 1.05; letter-spacing: -0.04em; font-weight: 600; max-width: 14ch; ${V.rv.end0}">${V.t.endH}</h2>
    <div style="position: relative; display: flex; gap: 12px; flex-wrap: wrap; ${V.rv.end1}">
      <a class="press" href="https://app.melfi.melik.dev" style="background: #2D5BE3; color: #fff; border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.openBrowser}</a>
      <a class="press" href="https://github.com/melik-droid/Melfi/releases/latest" style="background: #fff; color: #16171B; border-radius: 14px; padding: 15px 22px; font-weight: 600">${V.t.android}</a>
      <a href="https://github.com/melik-droid/Melfi" style="color: #7D9BFF; font-weight: 600; padding: 15px 10px">${V.t.source}</a>
    </div>
  </div>
</section>

<footer style="border-top: 1px solid #E4E5E9">
  <div style="max-width: 1120px; margin: 0 auto; padding: 24px; display: flex; justify-content: space-between; gap: 16px; flex-wrap: wrap; font-size: 13px; color: #62656D">
    <span>Melik · MIT</span>
    <span style="display: flex; gap: 18px"><a href="https://github.com/melik-droid/Melfi" style="color: #62656D">GitHub</a><a href="https://melik.dev" style="color: #62656D">melik.dev</a></span>
  </div>
</footer>
</div>`;
