import { PALETTE } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'
import fs from 'node:fs'
import { loadImage } from 'canvas'

const OUT = path.resolve('public/assets/sprites/_review_sheet.png')

const SECTIONS = [
  { title: 'Bumpy', dir: 'bumpy', files: ['bumpy_idle.png','bumpy_jump.png','bumpy_fall.png','bumpy_worried.png','bumpy_dead.png'] },
  { title: 'Floors', dir: 'floors', files: ['red.png','ice.png','honey.png','brick.png','green_4.png','green_3.png','green_2.png','green_1.png','spike.png','bumper.png','cloud.png','arrow_up.png','arrow_down.png','arrow_left.png','arrow_right.png'] },
  { title: 'Walls', dir: 'walls', files: ['solid.png','gate_closed.png','gate_open.png'] },
  { title: 'Fruits', dir: 'fruits', files: ['strawberry.png','cake.png','icecream.png','lollipop.png','drum.png','lantern.png','cherry.png'] },
  { title: 'Decor', dir: 'decor', files: ['teddy.png','balloon.png','curtain.png','exit.png'] },
]

const PAD = 8
const LABEL_H = 12
const SLOT_W = 56
const SLOT_H = 56
const SECTION_HEADER_H = 16
const COLS = 8

export async function generate() {
  console.log('Generating review sheet...')
  let totalRows = 0
  for (const sec of SECTIONS) {
    const rows = Math.ceil(sec.files.length / COLS)
    totalRows += rows
  }
  const W = COLS * SLOT_W + PAD * 2
  const H = totalRows * (SLOT_H + LABEL_H) + SECTIONS.length * SECTION_HEADER_H + PAD * 2

  const { cv, ctx } = newCanvas(W, H)
  // background
  px(ctx, 0, 0, W, H, '#0a0a3a')
  // sparse stars
  for (let i = 0; i < 80; i++) {
    const x = (i * 73) % W
    const y = (i * 137) % H
    px(ctx, x, y, 1, 1, PALETTE.star)
  }

  let y = PAD
  ctx.font = '10px monospace'
  ctx.textBaseline = 'top'

  for (const sec of SECTIONS) {
    // section header
    ctx.fillStyle = PALETTE.curtain_red
    ctx.fillText(`▌ ${sec.title.toUpperCase()}`, PAD, y)
    y += SECTION_HEADER_H

    let col = 0
    for (const file of sec.files) {
      const x = PAD + col * SLOT_W
      // slot border
      ctx.strokeStyle = PALETTE.bg_stripe_b
      ctx.lineWidth = 1
      ctx.strokeRect(x + 0.5, y + 0.5, SLOT_W - 4, SLOT_H - 4)

      const imgPath = path.resolve('public/assets/sprites', sec.dir, file)
      try {
        const img = await loadImage(fs.readFileSync(imgPath))
        // draw the sprite scaled 2x, centered
        const scale = Math.min((SLOT_W - 8) / img.width, (SLOT_H - 8) / img.height, 2)
        const sw = img.width * scale
        const sh = img.height * scale
        ctx.imageSmoothingEnabled = false
        ctx.drawImage(img, Math.floor(x + (SLOT_W - sw) / 2), Math.floor(y + (SLOT_H - sh) / 2 - 2), Math.floor(sw), Math.floor(sh))
      } catch (e) {
        ctx.fillStyle = '#ff0000'
        ctx.fillText('MISS', x + 12, y + 20)
      }

      // label
      ctx.fillStyle = PALETTE.text
      ctx.font = '7px monospace'
      const label = file.replace('.png', '')
      ctx.fillText(label.length > 11 ? label.slice(0, 10) + '…' : label, x + 4, y + SLOT_H - LABEL_H + 1)
      ctx.font = '10px monospace'

      col++
      if (col >= COLS) {
        col = 0
        y += SLOT_H + LABEL_H
      }
    }
    if (col !== 0) y += SLOT_H + LABEL_H
    y += 4 // gap between sections
  }

  save(cv, OUT)
}
