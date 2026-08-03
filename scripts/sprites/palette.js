// Single source of truth for the project's palette. Mirrored in src/engine/constants.ts.
// Edit colors here, regenerate sprites, then update constants.ts to match.
export const PALETTE = {
  bg: '#0a0a3a',
  bg_stripe_a: '#1a1052',
  bg_stripe_b: '#2c1a6e',
  curtain_red: '#e84050',
  curtain_red_dark: '#a02030',
  decor: '#241f5a',
  decor_dark: '#181440',
  star: '#3a3a8e',
  star_bright: '#7a7ade',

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

  wall: '#a04020',
  wall_top: '#d06040',
  gate_closed: '#9a5ad6',

  bumpy_face: '#ff8038',
  bumpy_face_light: '#ffb878',
  bumpy_face_shadow: '#9a4218',
  bumpy_features: '#1a0a0a',
  bumpy_eye: '#fff0e0',
  bumpy_dying: '#ff2030',

  fruit_red: '#e63040',
  fruit_pink: '#ff7080',
  fruit_yellow: '#fff088',
  fruit_green: '#3aae3a',
  fruit_orange: '#ff9020',
  fruit_brown: '#a04020',
  fruit_white: '#ffe0d8',

  exit_outer: '#ff9020',
  exit_mid: '#ff5030',
  exit_inner: '#fff088',
}

// Standard sprite sizes
export const SIZES = {
  CELL_W: 40,
  CELL_H: 32,
  FLOOR_BAR_H: 7,
  BUMPY: 24,
  FRUIT: 16,
  WALL_W: 4,
  WALL_H: 28,
}
