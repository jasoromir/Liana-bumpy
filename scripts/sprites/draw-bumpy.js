import { PALETTE, SIZES } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'

const OUT = (name) => path.resolve('public/assets/sprites/bumpy', name)

// All Bumpy sprites: 24x24 px, anchored at center.
// Mood: idle (happy), worried, shock, dead.
function drawHead(ctx, mood, options = {}) {
  const cx = 12, cy = 12
  const r = options.squash ?? 9

  // body — circular face, perfect circle scaled
  fillCircle(ctx, cx, cy, r, PALETTE.bumpy_face)
  // outer rim shadow
  fillCircle(ctx, cx, cy + 1, r, PALETTE.bumpy_face_shadow, { ringOnly: true })
  // top highlight
  fillCircle(ctx, cx - 2, cy - 3, 3, PALETTE.bumpy_face_light)

  if (mood === 'dead') {
    // X eyes
    px(ctx, cx - 5, cy - 2, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx - 4, cy - 1, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx - 3, cy, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx - 5, cy, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx - 3, cy - 2, 1, 1, PALETTE.bumpy_features)

    px(ctx, cx + 3, cy - 2, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 4, cy - 1, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 5, cy, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 5, cy - 2, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 3, cy, 1, 1, PALETTE.bumpy_features)
    return
  }

  // eye whites
  px(ctx, cx - 5, cy - 2, 3, 4, PALETTE.bumpy_eye)
  px(ctx, cx + 2, cy - 2, 3, 4, PALETTE.bumpy_eye)
  // pupils
  if (mood === 'shock') {
    // wide pupils, small
    px(ctx, cx - 4, cy - 1, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 3, cy - 1, 1, 1, PALETTE.bumpy_features)
  } else {
    // normal pupils
    px(ctx, cx - 4, cy - 1, 2, 2, PALETTE.bumpy_features)
    px(ctx, cx + 3, cy - 1, 2, 2, PALETTE.bumpy_features)
  }

  // mouth
  if (mood === 'happy') {
    px(ctx, cx - 2, cy + 4, 4, 1, PALETTE.bumpy_features)
    px(ctx, cx - 3, cy + 3, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 2, cy + 3, 1, 1, PALETTE.bumpy_features)
  } else if (mood === 'worried') {
    px(ctx, cx - 2, cy + 4, 4, 1, PALETTE.bumpy_features)
    px(ctx, cx - 3, cy + 5, 1, 1, PALETTE.bumpy_features)
    px(ctx, cx + 2, cy + 5, 1, 1, PALETTE.bumpy_features)
  } else if (mood === 'shock') {
    // open O mouth
    px(ctx, cx - 1, cy + 3, 3, 3, PALETTE.bumpy_features)
    px(ctx, cx, cy + 4, 1, 1, PALETTE.bumpy_face_shadow)
  }
}

function fillCircle(ctx, cx, cy, r, color, opts = {}) {
  ctx.fillStyle = color
  for (let dy = -r; dy <= r; dy++) {
    for (let dx = -r; dx <= r; dx++) {
      const dist2 = dx * dx + dy * dy
      const inside = dist2 <= r * r
      const onRim = opts.ringOnly ? (dist2 > (r - 1) * (r - 1) && inside) : inside
      if (onRim) {
        ctx.fillRect(Math.floor(cx + dx), Math.floor(cy + dy), 1, 1)
      }
    }
  }
}

export function generate() {
  console.log('Generating Bumpy sprites...')

  // idle (happy)
  {
    const { cv, ctx } = newCanvas(SIZES.BUMPY, SIZES.BUMPY)
    drawHead(ctx, 'happy')
    save(cv, OUT('bumpy_idle.png'))
  }
  // jump (happy, slightly stretched)
  {
    const { cv, ctx } = newCanvas(SIZES.BUMPY, SIZES.BUMPY)
    drawHead(ctx, 'happy')
    save(cv, OUT('bumpy_jump.png'))
  }
  // fall (shock)
  {
    const { cv, ctx } = newCanvas(SIZES.BUMPY, SIZES.BUMPY)
    drawHead(ctx, 'shock')
    save(cv, OUT('bumpy_fall.png'))
  }
  // worried (stuck in honey)
  {
    const { cv, ctx } = newCanvas(SIZES.BUMPY, SIZES.BUMPY)
    drawHead(ctx, 'worried')
    save(cv, OUT('bumpy_worried.png'))
  }
  // dead
  {
    const { cv, ctx } = newCanvas(SIZES.BUMPY, SIZES.BUMPY)
    drawHead(ctx, 'dead')
    save(cv, OUT('bumpy_dead.png'))
  }
}
