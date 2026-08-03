import { PALETTE, SIZES } from './palette.js'
import { newCanvas, save, px } from './draw-helpers.js'
import path from 'node:path'

const OUT = (name) => path.resolve('public/assets/sprites/fruits', name)
const S = SIZES.FRUIT

function strawberry() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2 + 1
  // body — heart-ish shape using rectangles
  px(ctx, cx - 4, cy - 1, 8, 4, PALETTE.fruit_red)
  px(ctx, cx - 3, cy + 3, 6, 2, PALETTE.fruit_red)
  px(ctx, cx - 1, cy + 5, 2, 1, PALETTE.fruit_red)
  // dimples
  px(ctx, cx - 2, cy, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx + 1, cy + 2, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx, cy - 1, 1, 1, PALETTE.fruit_yellow)
  // leaves
  px(ctx, cx - 3, cy - 3, 6, 1, PALETTE.fruit_green)
  px(ctx, cx - 2, cy - 4, 4, 1, PALETTE.fruit_green)
  px(ctx, cx - 1, cy - 5, 2, 1, PALETTE.fruit_green)
  save(cv, OUT('strawberry.png'))
}

function cake() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2 + 1
  // base
  px(ctx, cx - 6, cy + 1, 12, 4, PALETTE.fruit_orange)
  // frosting
  px(ctx, cx - 6, cy - 1, 12, 2, PALETTE.fruit_pink)
  px(ctx, cx - 5, cy - 2, 10, 1, PALETTE.fruit_pink)
  // candle
  px(ctx, cx - 1, cy - 5, 2, 3, PALETTE.fruit_yellow)
  // flame
  px(ctx, cx, cy - 7, 1, 2, PALETTE.fruit_red)
  // base shadow
  px(ctx, cx - 6, cy + 5, 12, 1, PALETTE.fruit_brown)
  save(cv, OUT('cake.png'))
}

function icecream() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2
  // cone
  px(ctx, cx - 3, cy + 1, 6, 1, PALETTE.fruit_brown)
  px(ctx, cx - 2, cy + 2, 4, 1, PALETTE.fruit_brown)
  px(ctx, cx - 1, cy + 3, 2, 1, PALETTE.fruit_brown)
  px(ctx, cx, cy + 4, 1, 1, PALETTE.fruit_brown)
  // scoop
  px(ctx, cx - 3, cy - 3, 6, 4, PALETTE.fruit_white)
  px(ctx, cx - 2, cy - 4, 4, 1, PALETTE.fruit_white)
  // cherry
  px(ctx, cx - 1, cy - 5, 2, 1, PALETTE.fruit_red)
  // sprinkle
  px(ctx, cx - 2, cy - 1, 1, 1, PALETTE.fruit_pink)
  px(ctx, cx + 1, cy - 2, 1, 1, PALETTE.fruit_yellow)
  save(cv, OUT('icecream.png'))
}

function lollipop() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2
  // stick
  px(ctx, cx, cy + 1, 1, 6, PALETTE.fruit_yellow)
  // candy disc
  px(ctx, cx - 3, cy - 3, 6, 4, PALETTE.fruit_pink)
  px(ctx, cx - 2, cy - 4, 4, 1, PALETTE.fruit_pink)
  px(ctx, cx - 2, cy + 1, 4, 1, PALETTE.fruit_pink)
  // swirl
  px(ctx, cx - 1, cy - 2, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx, cy - 1, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx + 1, cy - 2, 1, 1, PALETTE.fruit_white)
  save(cv, OUT('lollipop.png'))
}

function drum() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2
  // body
  px(ctx, cx - 6, cy - 2, 12, 6, PALETTE.fruit_red)
  // top rim
  px(ctx, cx - 6, cy - 3, 12, 1, PALETTE.fruit_yellow)
  px(ctx, cx - 6, cy - 2, 12, 1, PALETTE.fruit_yellow)
  // bottom rim
  px(ctx, cx - 6, cy + 4, 12, 1, PALETTE.fruit_yellow)
  // zigzag pattern
  px(ctx, cx - 5, cy, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx - 3, cy + 2, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx - 1, cy, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx + 1, cy + 2, 1, 1, PALETTE.fruit_yellow)
  px(ctx, cx + 3, cy, 1, 1, PALETTE.fruit_yellow)
  // sticks
  px(ctx, cx - 7, cy - 5, 1, 4, PALETTE.fruit_brown)
  px(ctx, cx + 7, cy - 5, 1, 4, PALETTE.fruit_brown)
  save(cv, OUT('drum.png'))
}

function lantern() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2
  // body
  px(ctx, cx - 4, cy - 3, 8, 7, PALETTE.fruit_orange)
  px(ctx, cx - 4, cy - 3, 8, 1, PALETTE.fruit_yellow)
  // glow window
  px(ctx, cx - 3, cy - 1, 6, 3, PALETTE.fruit_yellow)
  // top loop
  px(ctx, cx - 1, cy - 5, 2, 1, PALETTE.bumpy_features)
  px(ctx, cx - 2, cy - 6, 1, 1, PALETTE.bumpy_features)
  px(ctx, cx + 1, cy - 6, 1, 1, PALETTE.bumpy_features)
  px(ctx, cx, cy - 7, 1, 1, PALETTE.bumpy_features)
  // base
  px(ctx, cx - 4, cy + 4, 8, 1, PALETTE.fruit_brown)
  save(cv, OUT('lantern.png'))
}

function cherry() {
  const { cv, ctx } = newCanvas(S, S)
  const cx = S / 2, cy = S / 2
  // two cherries
  px(ctx, cx - 4, cy + 1, 4, 4, PALETTE.fruit_red)
  px(ctx, cx - 3, cy, 2, 1, PALETTE.fruit_red)
  px(ctx, cx + 1, cy + 1, 4, 4, PALETTE.fruit_red)
  px(ctx, cx + 2, cy, 2, 1, PALETTE.fruit_red)
  // shines
  px(ctx, cx - 3, cy + 1, 1, 1, PALETTE.fruit_pink)
  px(ctx, cx + 2, cy + 1, 1, 1, PALETTE.fruit_pink)
  // stems
  px(ctx, cx - 2, cy - 4, 1, 5, PALETTE.fruit_green)
  px(ctx, cx + 2, cy - 4, 1, 5, PALETTE.fruit_green)
  // leaf
  px(ctx, cx, cy - 5, 2, 1, PALETTE.fruit_green)
  px(ctx, cx + 1, cy - 4, 1, 1, PALETTE.fruit_green)
  save(cv, OUT('cherry.png'))
}

export function generate() {
  console.log('Generating fruit sprites...')
  strawberry()
  cake()
  icecream()
  lollipop()
  drum()
  lantern()
  cherry()
}
