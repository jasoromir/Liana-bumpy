# Bumpy — Godot 4 port

A faithful Godot 4 reimplementation of the Bumpy clone, ported from the
TypeScript engine in `../src/engine`.

## ⚠️ Design decision: grid-discrete, NOT continuous physics

This project deliberately does **not** use `CharacterBody2D`, gravity, or
`move_and_slide()`. Per the confirmed mechanics spec, Bumpy is a **100%
grid-locked** puzzle bouncer:

- The board is a fixed **8 columns × 6 rows** of cells.
- Bumpy always occupies exactly one cell `(c, r)`.
- A **phase** (`bouncing`/`hopping`/`rising`/`falling`/`stuck`/`dead`/`won`)
  describes what he's doing inside / transitioning out of that cell.
- Movement is **one cell per bounce-tick**. There are no velocity floats.
- Full state = `(c, r, phase, jump_shift_used, slide_dir)` — enumerable, so
  every level stays BFS-solvable/verifiable.

A generic "gravity + rebound velocity" approach was tried earlier and rejected
because it makes levels reflex-based and not cleanly solvable. Don't reintroduce
it.

## How to run locally

1. Open Godot 4.7+ → **Import** → select `bumpy-godot/project.godot`.
2. Press **F5** (or the Play button). The main campaign loads.

## Controls

| Key            | Action                          |
|----------------|---------------------------------|
| ← / →          | Hop one cell sideways           |
| Space / Z / ↑  | Jump (hold to keep rising)      |
| ↓              | Cancel rise / force low profile |
| R              | Restart the current level       |
| M              | Toggle music                    |
| F11            | Toggle fullscreen (desktop)     |

## Web export

This project now includes:

- `export_presets.cfg` with a `Web` preset that writes to `build/web/index.html`
- `.github/workflows/deploy-godot-web.yml` to export and publish to GitHub Pages

### One-time GitHub setup

1. Push this repository to GitHub.
2. In **Settings → Pages**, set **Source** to **GitHub Actions**.
3. Push to your default branch or run the workflow manually.

After the workflow finishes, GitHub Pages will host the exported Godot build
for free.

### Local web export

If you have Godot export templates installed, you can build the browser version
locally from the terminal:

```sh
mkdir -p bumpy-godot/build/web
godot --headless --log-file /tmp/bumpy-godot-export.log --path bumpy-godot --export-release Web build/web/index.html
```

Then serve `bumpy-godot/build/web/` with any static server.

## File map (1:1 with the TS engine)

| Godot file                  | Ported from              | Role |
|-----------------------------|--------------------------|------|
| `scripts/constants.gd` (autoload `C`) | `constants.ts`  | Layout, cadences, palette |
| `scripts/world.gd`          | `world.ts`               | Level model, edges, tile rules |
| `scripts/levels.gd`         | `types.ts` + `test-arena.ts` | Level factories + test level |
| `scripts/player.gd`         | `bumpy.ts`               | Bounce state machine + draw |
| `scripts/world_view.gd`     | `renderer.ts`            | Draws floors/walls/fruit/exit |
| `scripts/main.gd`           | `game.ts`                | Game loop, HUD, reset/win |
| `scenes/Main.tscn`          | —                        | Scene graph |

## Cadences

Times moved from milliseconds (TS) to seconds (Godot `_process` dt):

| Constant       | TS (ms) | Godot (s) |
|----------------|---------|-----------|
| `BOUNCE_S`     | 360     | 0.360     |
| `HOP_S`        | 240     | 0.240     |
| `JUMP_RISE_S`  | 200     | 0.200     |
| `FALL_S`       | 240     | 0.240     |

## Art

Rendering is **procedural placeholder art** (drawn in `_draw()`), so the project
runs immediately with no binary asset imports. To move to real pixel art:

1. Import your PNGs from `../public/assets/sprites/` into `bumpy-godot/assets/`.
2. In Project Settings, texture filter is already set to **Nearest** (crisp pixels).
3. Either swap the `_draw()` calls for `Sprite2D` nodes, or — the more idiomatic
   route — build a `TileMapLayer` for floors/walls with a **Custom Data Layer**
   `tile_type` (String) and read it back, while keeping `world.gd` as the
   authoritative simulation. The grid model maps cleanly onto tile coordinates.

## Notes for browser play

- The project now starts windowed by default; desktop players can still use `F11`.
- `Esc` only quits on desktop, since browsers do not allow pages to close themselves.
- Title music does not autoplay on the start screen in the browser because modern browsers block audio before the first user interaction.
