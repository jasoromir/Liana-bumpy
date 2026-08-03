import { PALETTE, SIZES } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'

const OUT = (name) => path.resolve('public/assets/sprites/floors', name)
const W = SIZES.CELL_W   // 40
const H = SIZES.CELL_H   // 32
const BAR_H = SIZES.FLOOR_BAR_H // 7
const BAR_Y = H - BAR_H

function drawBar(ctx, x, y, w, h, body, top, under) {
  px(ctx, x, y, w, h, body)
  px(ctx, x, y, w, 2, top)
  px(ctx, x, y + h - 1, w, 1, under)
}

function dimples(ctx, baseX, baseY, w, color) {
  for (let i = 4; i < w - 4; i += 6) {
    px(ctx, baseX + i, baseY + 3, 2, 1, color)
  }
}

function drawRed() {
  const { cv, ctx } = newCanvas(W, H)
  drawBar(ctx, 0, BAR_Y, W, BAR_H, PALETTE.red, PALETTE.red_top, PALETTE.red_under)
  // subtle dimple highlights
  dimples(ctx, 0, BAR_Y, W, PALETTE.red_top)
  save(cv, OUT('red.png'))
}

function drawIce() {
  const { cv, ctx } = newCanvas(W, H)
  drawBar(ctx, 0, BAR_Y, W, BAR_H, PALETTE.ice, PALETTE.ice_top, PALETTE.ice_under)
  // glints
  px(ctx, 6, BAR_Y + 3, 1, 1, PALETTE.cloud_top)
  px(ctx, 16, BAR_Y + 4, 1, 1, PALETTE.cloud_top)
  px(ctx, 28, BAR_Y + 3, 1, 1, PALETTE.cloud_top)
  save(cv, OUT('ice.png'))
}

function drawHoney() {
  const { cv, ctx } = newCanvas(W, H + 4) // taller to allow drips
  drawBar(ctx, 0, BAR_Y, W, BAR_H, PALETTE.honey, PALETTE.honey_top, PALETTE.honey_under)
  // drips
  px(ctx, 6, BAR_Y + BAR_H, 2, 3, PALETTE.honey)
  px(ctx, 7, BAR_Y + BAR_H + 3, 1, 1, PALETTE.honey)
  px(ctx, 18, BAR_Y + BAR_H, 2, 4, PALETTE.honey)
  px(ctx, 19, BAR_Y + BAR_H + 4, 1, 1, PALETTE.honey)
  px(ctx, 30, BAR_Y + BAR_H, 2, 2, PALETTE.honey)
  // glisten
  px(ctx, 8, BAR_Y + 1, 4, 1, PALETTE.honey_top)
  save(cv, OUT('honey.png'))
}

function drawBrick() {
  const { cv, ctx } = newCanvas(W, H)
  px(ctx, 0, BAR_Y, W, BAR_H, PALETTE.brick)
  px(ctx, 0, BAR_Y, W, 1, PALETTE.brick_top)
  // mortar lines
  px(ctx, 0, BAR_Y + 3, W, 1, PALETTE.brick_mortar)
  // verticals row 1
  for (let x = 6; x < W; x += 12) px(ctx, x, BAR_Y, 1, 3, PALETTE.brick_mortar)
  // verticals row 2 (staggered)
  for (let x = 12; x < W; x += 12) px(ctx, x, BAR_Y + 4, 1, 3, PALETTE.brick_mortar)
  save(cv, OUT('brick.png'))
}

function drawGreen() {
  // four versions: full / 3 / 2 / 1
  for (const dur of [4, 3, 2, 1]) {
    const { cv, ctx } = newCanvas(W, H)
    const innerW = W * (dur / 4)
    const innerX = (W - innerW) / 2
    drawBar(ctx, innerX, BAR_Y, innerW, BAR_H, PALETTE.green, PALETTE.green_top, PALETTE.green_under)
    save(cv, OUT(`green_${dur}.png`))
  }
}

function drawSpike() {
  const { cv, ctx } = newCanvas(W, H)
  // baseline
  px(ctx, 0, BAR_Y + 5, W, 2, PALETTE.spike_under)
  // teeth pattern: 6 teeth across the cell
  const teeth = 6
  const tw = W / teeth
  for (let i = 0; i < teeth; i++) {
    const baseX = i * tw
    // pixel triangle
    for (let row = 0; row < 6; row++) {
      const y = BAR_Y + row
      const inset = Math.floor((6 - row) / 2)
      const x = baseX + inset
      const w = Math.max(0, Math.floor(tw) - inset * 2)
      if (w > 0) px(ctx, x, y, w, 1, PALETTE.spike)
    }
    // highlight top tip
    px(ctx, baseX + Math.floor(tw / 2) - 1, BAR_Y, 2, 2, PALETTE.spike_top)
  }
  save(cv, OUT('spike.png'))
}

function drawBumper() {
  const { cv, ctx } = newCanvas(W, H)
  // big triangle, point up
  const apexY = 6
  const baseY = H - 4
  const w = W - 6
  const baseX = 3
  for (let y = apexY; y <= baseY; y++) {
    const t = (y - apexY) / (baseY - apexY)
    const halfW = (w / 2) * t
    const cx = W / 2
    px(ctx, Math.floor(cx - halfW), y, Math.ceil(halfW * 2), 1, PALETTE.bumper)
  }
  // inner highlight triangle
  for (let y = apexY + 4; y <= baseY - 2; y++) {
    const t = (y - (apexY + 4)) / (baseY - 2 - apexY - 4)
    const halfW = ((w - 10) / 2) * t
    const cx = W / 2
    px(ctx, Math.floor(cx - halfW), y, Math.ceil(halfW * 2), 1, PALETTE.bumper_top)
  }
  // base shadow
  px(ctx, baseX, baseY, w, 1, PALETTE.bumper_under)
  void baseX
  save(cv, OUT('bumper.png'))
}

function drawCloud() {
  const { cv, ctx } = newCanvas(W, H)
  // four overlapping circular lobes filling top of cell
  const cy = H - 14
  for (let i = 0; i <= 4; i++) {
    const cx = 4 + (i / 4) * (W - 8)
    fillPixCircle(ctx, cx, cy, 6, PALETTE.cloud)
  }
  // top highlight
  for (let i = 0; i <= 4; i++) {
    const cx = 4 + (i / 4) * (W - 8)
    px(ctx, cx - 2, cy - 5, 4, 1, PALETTE.cloud_top)
  }
  // bottom shade
  px(ctx, 2, cy + 3, W - 4, 1, PALETTE.cloud_under)
  save(cv, OUT('cloud.png'))
}

function fillPixCircle(ctx, cx, cy, r, color) {
  ctx.fillStyle = color
  for (let dy = -r; dy <= r; dy++) {
    for (let dx = -r; dx <= r; dx++) {
      if (dx * dx + dy * dy <= r * r) {
        ctx.fillRect(Math.floor(cx + dx), Math.floor(cy + dy), 1, 1)
      }
    }
  }
}

function drawArrow(dir) {
  const { cv, ctx } = newCanvas(W, H)
  drawBar(ctx, 0, BAR_Y, W, BAR_H, PALETTE.arrow, PALETTE.arrow_top, PALETTE.bumpy_face_shadow)
  // glyph: triangle pointing dir
  ctx.fillStyle = PALETTE.arrow_glyph
  const cx = W / 2
  const cy = BAR_Y + BAR_H / 2
  // small chevron
  if (dir === 'down') drawTri(ctx, cx, cy + 1, 3, 'down', PALETTE.arrow_glyph)
  else if (dir === 'up') drawTri(ctx, cx, cy - 1, 3, 'up', PALETTE.arrow_glyph)
  else if (dir === 'left') drawTri(ctx, cx - 1, cy, 3, 'left', PALETTE.arrow_glyph)
  else if (dir === 'right') drawTri(ctx, cx + 1, cy, 3, 'right', PALETTE.arrow_glyph)
  save(cv, OUT(`arrow_${dir}.png`))
}

function drawTri(ctx, cx, cy, size, dir, color) {
  for (let i = 0; i < size; i++) {
    const len = (size - i) * 2 - 1
    if (dir === 'down') px(ctx, cx - (size - 1 - i), cy - size + 1 + i, len, 1, color)
    if (dir === 'up') px(ctx, cx - (size - 1 - i), cy + size - 1 - i, len, 1, color)
    if (dir === 'right') px(ctx, cx - size + 1 + i, cy - (size - 1 - i), 1, len, color)
    if (dir === 'left') px(ctx, cx + size - 1 - i, cy - (size - 1 - i), 1, len, color)
  }
}

export function generate() {
  console.log('Generating floor sprites...')
  drawRed()
  drawIce()
  drawHoney()
  drawBrick()
  drawGreen()
  drawSpike()
  drawBumper()
  drawCloud()
  for (const d of ['up', 'down', 'left', 'right']) drawArrow(d)
}
