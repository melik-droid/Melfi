# Landing page

The page at [melfi.melik.dev](https://melfi.melik.dev): what Melfi does, a live copy of its Özet screen, and where to get it. Static files, no build step.

```
site/
  public/            what gets served
    index.html       shell and <noscript> fallback
    gizlilik.html    who can see what, in Turkish; the app opens it at /gizlilik
    privacy.html     the same in English, at /privacy
    main.js          mounts the page
    app.js           state and behaviour (the Page component)
    mini.js          the demo on a phone-sized screen (the wide window needs 800 px)
    view.js          the markup, as an htm template
    text.js          the words, Turkish and English
    releases.js      generated from CHANGELOG.md's Highlights by ../build-releases.mjs; not in git
    logic.js         pure parts: figures, the quick-add reader, the installment plan
    style.css        fonts, the theme colors (CSS variables), the blue sections, the text pages and what inline styles cannot hold
    img/             the 3D objects, drawn by ../art.py
    theme.js         sets light or dark before the first paint (saved choice, else the system's)
    vendor/          preact and htm, copied as they are (MIT, Apache-2.0)
    fonts/           Geist and Geist Mono, from assets/fonts
    og.png           the share image, made from ../og.html
    _headers         security and cache headers for Cloudflare
  og.html            source of public/og.png
  art.py             draws public/img with Blender's Python module
  build-releases.mjs writes public/releases.js from CHANGELOG.md
  test/              images.test.mjs, logic.test.mjs, privacy.test.mjs, releases.test.mjs
  wrangler.jsonc
```

## Run it

```bash
node site/build-releases.mjs                          # the release notes; without it the list is empty
python3 -m http.server 8000 --directory site/public   # then open http://localhost:8000
node --test site/test/*.test.mjs
```

Cloudflare serves `gizlilik.html` at `/gizlilik`; this simple server only knows it by its file name, so links between the privacy pages do not work there.

## Share image

`public/og.png` (1200 x 630) is the picture link previews show. Edit `og.html`, then render it with any Chromium browser, for example:

```bash
"/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" --headless=new --hide-scrollbars \
  --force-device-scale-factor=1 --window-size=1200,630 \
  --screenshot="$PWD/site/public/og.png" "file://$PWD/site/og.html"
```

## Deploy

`.github/workflows/site.yml` tests, writes `public/releases.js` and deploys on every push to `main` that touches `site/`, and after every successful release. It uses the same Cloudflare secrets as the release workflow. The web app (`app.melfi.melik.dev`) is a different Worker and is not touched.

## Notes

- The privacy pages are plain HTML and work without JavaScript. A change to what sync sends or keeps (`lib/data/sync/record_codec.dart`, `supabase/migrations`) belongs in both of them, with a new date at the end. `data-lang` on `<html>` tells `theme.js` to leave their language alone.
- The colors are CSS variables in `style.css`, with the same light and dark values as `lib/design/tokens.dart` (`LIGHT` and `DARK` in `logic.js` mirror them for the pieces drawn in JS). One theme drives the whole page, the demo window and the phone. The header button, the demo's command palette and the system setting (until a choice is saved in `localStorage`) all switch it.
- The design came from a Claude Design canvas; `docs/superpowers/specs/2026-12-09-landing-site-design.md` says what the code builds.
- The demo uses invented figures. The month strip walks November: the entries in `logic.js` (`EVENTS`) add up to the ₺20.157 the demo window shows on the 24th.
- The installment toy follows `installmentCuts` in `lib/domain/installments.dart`; if that rule changes, change `taksitPlan` and its tests.
- To update preact or htm, copy `dist/preact.module.js` and `dist/htm.module.js` from the npm packages and remove the source-map comment.
