# Bumpy — birthday gift build

A pixel-art clone of *Bumpy's Arcade Fantasy*. 12 hand-tuned levels arranged on the level-select screen to spell **36**. Beating all 12 surfaces a QR code that unlocks the birthday landing page (audio, photos, message, animated present box revealing a Pilates voucher).

## Stack
- TypeScript + Vite + vanilla HTML5 Canvas
- Express static server (Railway target)
- 16x16 tiles, integer scaling, dark-blue palette

## Layout
- `src/engine/` — game loop, input, renderer, physics
- `src/levels/` — level JSON + level types
- `src/ui/` — menus, level-select, win screen
- `src/landing/` — prize-reveal page (gated by URL slug)
- `public/assets/` — sprites, audio, fonts
- `server/` — Express static server for Railway
- `landing-assets/` — user-supplied photos and audio (gitignored)

## Dev
```
npm install
npm run dev          # vite dev server
npm run build        # type-check + bundle to dist/
npm run start        # serve dist/ via express (what Railway runs)
```
