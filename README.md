# Website of stanler-nvim-setup

Served by GitHub Pages from `docs/` on the `gh-pages` branch: https://xstanler.github.io/stanler-nvim-setup/

| Change | Then run |
|---|---|
| Text in `docs/index.html` | `python tools/build.py` (rewrites `index.md`, `llms.txt`, `sitemap.xml`) |
| Chrome artwork (`tools/chrome.py`) | `python tools/chrome.py` (needs numpy, scipy, Pillow and `tools/ttf/Unbounded.ttf`) |
| Anything | `node tools/check.js` (screenshots and checks in `tools/shots/`, rewrites `assets/og.png`; needs `playwright-core` in `tools/`) |

The plugin list lives in the table in `docs/index.html`; the player reads it from there. Keep it in step with
`lua/stanler/plugins/` on `master`.

Fonts (SIL Open Font License, from Google Fonts): Unbounded, Michroma, Onest, Sometype Mono, Pixelify Sans.
