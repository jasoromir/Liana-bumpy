import { createCanvas } from 'canvas'
import fs from 'node:fs'
import path from 'node:path'

export function newCanvas(w, h) {
  const cv = createCanvas(w, h)
  const ctx = cv.getContext('2d')
  ctx.imageSmoothingEnabled = false
  return { cv, ctx }
}

export function save(cv, outPath) {
  fs.mkdirSync(path.dirname(outPath), { recursive: true })
  fs.writeFileSync(outPath, cv.toBuffer('image/png'))
  console.log(`  wrote ${path.relative(process.cwd(), outPath)}`)
}

// Pixel-art rectangle (no antialiasing)
export function px(ctx, x, y, w, h, color) {
  ctx.fillStyle = color
  ctx.fillRect(Math.floor(x), Math.floor(y), Math.floor(w), Math.floor(h))
}
