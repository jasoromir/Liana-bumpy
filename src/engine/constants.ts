// Layout — 8 cols × 6 rows of cells, fixed level size.
export const VIEW_W = 320
export const VIEW_H = 240

export const COLS = 8
export const ROWS = 6
export const CELL_W = 40
export const CELL_H = 32

export const TOP_HUD = 16
export const BOT_HUD = 32
// Playable area: y in [TOP_HUD, TOP_HUD + ROWS*CELL_H) = [16, 208)

// Cadences (milliseconds)
export const BOUNCE_MS = 360       // one full bounce in place
export const HOP_MS = 240          // one full bounce that lands one cell sideways
export const JUMP_RISE_MS = 200    // time to ascend one row
export const FALL_MS = 240         // time to descend one row

// Bumpy
export const BUMPY_RADIUS = 10
export const BOUNCE_HEIGHT = 18    // pixels above the platform Bumpy reaches at apex

export const PALETTE = {
  // Background
  bg: '#0a0a3a',
  bg_stripe_a: '#1a1052',
  bg_stripe_b: '#2c1a6e',
  curtain_red: '#e84050',
  curtain_red_dark: '#a02030',

  decor: '#241f5a',
  decor_dark: '#181440',
  star: '#3a3a8e',
  star_bright: '#7a7ade',

  // Floor types
  red: '#d62848',
  red_top: '#ff7a90',
  red_under: '#5a1024',

  ice: '#5cc8ff',
  ice_top: '#c8eaff',
  ice_under: '#1a4a7a',

  bumper: '#ff9020',
  bumper_top: '#ffd060',
  bumper_under: '#7a3a08',

  spike: '#ff5030',
  spike_top: '#ffa830',
  spike_under: '#9a1010',

  cloud: '#e8e8ff',
  cloud_top: '#ffffff',
  cloud_under: '#a0a0d0',

  green: '#3aae3a',
  green_top: '#90e890',
  green_under: '#1a5a1a',

  brick: '#a04020',
  brick_mortar: '#601020',
  brick_top: '#d06040',

  arrow: '#9a5ad6',
  arrow_top: '#d8a8ff',
  arrow_glyph: '#ffffff',

  honey: '#d8a020',
  honey_top: '#ffe070',
  honey_under: '#7a5a00',

  // Walls (between cells)
  wall: '#a04020',
  wall_top: '#d06040',
  gate_open: 'rgba(154,90,214,0.3)',
  gate_closed: '#9a5ad6',

  // Bumpy
  bumpy_face: '#ff8038',
  bumpy_face_light: '#ffb878',
  bumpy_face_shadow: '#9a4218',
  bumpy_features: '#1a0a0a',
  bumpy_eye: '#fff0e0',
  bumpy_dying: '#ff2030',

  // Fruits
  fruit_red: '#e63040',
  fruit_pink: '#ff7080',
  fruit_yellow: '#fff088',
  fruit_green: '#3aae3a',
  fruit_orange: '#ff9020',
  fruit_brown: '#a04020',
  fruit_white: '#ffe0d8',

  // Exit portal
  exit_outer: '#ff9020',
  exit_mid: '#ff5030',
  exit_inner: '#fff088',

  // UI
  text: '#ffe8c8',
  text_dim: '#7060a0',
  text_accent: '#ff7a90',
  hud_bar: '#5a1024',
  hud_bar_top: '#d62848',
} as const
