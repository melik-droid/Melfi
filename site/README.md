# Landing page

The page at [melfi.melik.dev](https://melfi.melik.dev): what Melfi does, a live copy of its Özet screen, and where to get it. Static files, no build step.

```
site/
  public/            what gets served
    index.html       shell and <noscript> fallback
    main.js          mounts the page
    app.js           state and behaviour (the Page component)
    view.js          the markup, as an htm template
    text.js          the words, Turkish and English
    logic.js         pure parts: figures, the quick-add reader, the installment plan
    style.css        fonts and the few rules inline styles cannot hold
    vendor/          preact and htm, copied as they are (MIT, Apache-2.0)
    fonts/           Geist and Geist Mono, from assets/fonts
    _headers         security and cache headers for Cloudflare
  test/logic.test.mjs
  wrangler.jsonc
```

## Run it

```bash
python3 -m http.server 8000 --directory site/public   # then open http://localhost:8000
node --test site/test/logic.test.mjs
```

## Deploy

`.github/workflows/site.yml` tests and deploys on every push to `main` that touches `site/`. It uses the same Cloudflare secrets as the release workflow. The web app (`app.melfi.melik.dev`) is a different Worker and is not touched.

## Notes

- The design came from a Claude Design canvas; `docs/superpowers/specs/2026-12-09-landing-site-design.md` says what the code builds.
- The demo uses invented figures. The month strip walks November: the entries in `logic.js` (`EVENTS`) add up to the ₺20.157 the demo window shows on the 24th.
- The installment toy follows `installmentCuts` in `lib/domain/installments.dart`; if that rule changes, change `taksitPlan` and its tests.
- The text in the "Why I built it" box is a placeholder until the owner writes it (`why` in `text.js`).
- To update preact or htm, copy `dist/preact.module.js` and `dist/htm.module.js` from the npm packages and remove the source-map comment.
