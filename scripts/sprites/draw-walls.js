import { PALETTE, SIZES } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'

const OUT = (name) => path.resolve('public/assets/sprites/walls', name)
const W = SIZES.WALL_W
const H = SIZES.WALL_H

function solid() {
  const { cv, ctx } = newCanvas(W, H)
  px(ctx, 0, 0, W, H, PALETTE.wall)
  px(ctx, 0, 0, W, 1, PALETTE.wall_top)
  px(ctx, 0, H - 1, W, 1, PALETTE.bumpy_features)
  // brick speckle
  for (let y = 4; y < H - 2; y += 6) px(ctx, 1, y, 2, 1, PALETTE.brick_mortar)
  save(cv, OUT('solid.png'))
}

function gateClosed() {
  const { cv, ctx } = newCanvas(W, H)
  px(ctx, 0, 0, W, H, PALETTE.gate_closed)
  for (let y = 1; y < H; y += 4) px(ctx, 0, y, W, 2, PALETTE.arrow_top)
  save(cv, OUT('gate_closed.png'))
}

function gateOpen() {
  const { cv, ctx } = newCanvas(W, H)
  // mostly transparent — render a faint dotted column
  for (let y = 2; y < H; y += 6) px(ctx, 1, y, 2, 1, PALETTE.arrow_top)
  save(cv, OUT('gate_open.png'))
}

export function generate() {
  console.log('Generating wall sprites...')
  solid()
  gateClosed()
  gateOpen()
}
