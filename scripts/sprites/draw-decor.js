import { PALETTE } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'

const OUT = (name) => path.resolve('public/assets/sprites/decor', name)

function fillEllipse(ctx, cx, cy, rx, ry, color) {
  ctx.fillStyle = color
  for (let dy = -ry; dy <= ry; dy++) {
    for (let dx = -rx; dx <= rx; dx++) {
      const r = (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry)
      if (r <= 1) ctx.fillRect(Math.floor(cx + dx), Math.floor(cy + dy), 1, 1)
    }
  }
}

function teddy() {
  const W = 64, H = 80
  const { cv, ctx } = newCanvas(W, H)
  // body
  fillEllipse(ctx, W / 2, H * 0.65, W * 0.4, H * 0.35, PALETTE.decor)
  // head
  fillEllipse(ctx, W / 2, H * 0.22, W * 0.32, H * 0.25, PALETTE.decor)
  // ears
  fillEllipse(ctx, W * 0.28, H * 0.05, W * 0.12, H * 0.1, PALETTE.decor)
  fillEllipse(ctx, W * 0.72, H * 0.05, W * 0.12, H * 0.1, PALETTE.decor)
  // muzzle
  fillEllipse(ctx, W / 2, H * 0.3, W * 0.13, H * 0.08, PALETTE.decor_dark)
  // arms (subtle)
  fillEllipse(ctx, W * 0.18, H * 0.55, W * 0.12, H * 0.18, PALETTE.decor)
  fillEllipse(ctx, W * 0.82, H * 0.55, W * 0.12, H * 0.18, PALETTE.decor)
  // feet
  fillEllipse(ctx, W * 0.32, H * 0.93, W * 0.14, H * 0.06, PALETTE.decor)
  fillEllipse(ctx, W * 0.68, H * 0.93, W * 0.14, H * 0.06, PALETTE.decor)
  save(cv, OUT('teddy.png'))
}

function balloon() {
  const W = 56, H = 96
  const { cv, ctx } = newCanvas(W, H)
  // envelope (pear)
  fillEllipse(ctx, W / 2, H * 0.32, W * 0.45, H * 0.4, PALETTE.decor)
  fillEllipse(ctx, W / 2, H * 0.55, W * 0.34, H * 0.18, PALETTE.decor)
  // basket
  px(ctx, W * 0.4, H * 0.78, W * 0.2, H * 0.1, PALETTE.decor)
  // ropes
  px(ctx, W * 0.42, H * 0.66, 1, H * 0.16, PALETTE.decor_dark)
  px(ctx, W * 0.58, H * 0.66, 1, H * 0.16, PALETTE.decor_dark)
  // seam
  px(ctx, W / 2, 4, 1, H * 0.6, PALETTE.decor_dark)
  save(cv, OUT('balloon.png'))
}

function curtain() {
  // 320x18 — top stripe + frill
  const W = 320, H = 18
  const { cv, ctx } = newCanvas(W, H)
  for (let x = 0; x < W; x += 6) {
    px(ctx, x, 0, 6, 16, (x / 6) % 2 === 0 ? PALETTE.bg_stripe_a : PALETTE.bg_stripe_b)
  }
  // scallop frill
  for (let x = 0; x < W; x += 8) {
    px(ctx, x, 16, 6, 2, PALETTE.curtain_red)
    px(ctx, x + 1, 18, 4, 0, PALETTE.curtain_red)  // overrun
  }
  save(cv, OUT('curtain.png'))
}

function exitPortal() {
  const W = 32, H = 32
  const { cv, ctx } = newCanvas(W, H)
  const cx = W / 2, cy = H / 2
  // outer
  fillEllipse(ctx, cx, cy, 12, 12, PALETTE.exit_outer)
  // mid
  fillEllipse(ctx, cx, cy, 9, 9, PALETTE.exit_mid)
  // inner
  fillEllipse(ctx, cx, cy, 5, 5, PALETTE.exit_inner)
  // pupil
  fillEllipse(ctx, cx, cy, 2, 2, PALETTE.bg)
  // sparkle
  px(ctx, cx - 1, cy - 4, 1, 1, PALETTE.fruit_white)
  save(cv, OUT('exit.png'))
}

export function generate() {
  console.log('Generating decor sprites...')
  teddy()
  balloon()
  curtain()
  exitPortal()
}
