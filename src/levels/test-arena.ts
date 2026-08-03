import { COLS, ROWS } from '../engine/constants'
import {
  type Cell, type Edge, type Level,
  emptyCell, floor, fruit, spawn, exit, openEdge, wallEdge,
} from './types'

// 8x6 test arena to verify mechanics. Layout:
//
// Row 0:  .  .  .  .  .  .  .  .
// Row 1:  R  .  .  R  .  .  R  R     (some red platforms with gaps to fall through)
// Row 2:  .  R  R  .  G  .  .  .     (green decay middle)
// Row 3:  R |R  I  I  I |R  R  R     (walls + ice slide row)
// Row 4:  .  .  .  .  .  Bk B  .     (bumper + brick)
// Row 5:  S  R  R  R  R  R  R  E     (spawn floor + exit)
//
// fruits scattered on rows 1, 2, 4
//
// "|" = wall on right edge of that cell

export function testArena(): Level {
  const cells: Cell[] = new Array(COLS * ROWS).fill(0).map(emptyCell)
  const set = (c: number, r: number, v: Cell) => { cells[r * COLS + c] = v }

  // row 5 (bottom) — full red floor with spawn at left and exit at right
  for (let c = 0; c < COLS; c++) set(c, 5, floor('red'))
  set(0, 5, spawn('red'))
  set(7, 5, exit('red'))

  // row 4 — sparse: bumper at col 5, brick at col 6
  set(5, 4, floor('bumper'))
  set(6, 4, floor('brick'))
  set(2, 4, fruit('strawberry'))

  // row 3 — wall-bounded ice strip
  set(0, 3, floor('red'))
  set(1, 3, floor('red'))
  set(2, 3, floor('ice'))
  set(3, 3, floor('ice'))
  set(4, 3, floor('ice'))
  set(5, 3, floor('red'))
  set(6, 3, floor('red'))
  set(7, 3, floor('red'))
  set(3, 3, fruit('lollipop', 'ice'))

  // row 2 — green decay
  set(1, 2, floor('red'))
  set(2, 2, floor('red'))
  set(4, 2, floor('green'))
  set(4, 2, fruit('cake', 'green'))

  // row 1 — sparse platforms with fruits
  set(0, 1, floor('red'))
  set(3, 1, floor('red'))
  set(6, 1, floor('red'))
  set(7, 1, floor('red'))
  set(0, 1, fruit('cherry', 'red'))
  set(3, 1, fruit('icecream', 'red'))

  // edges — by default open
  const rightEdges: Edge[] = new Array((COLS - 1) * ROWS).fill(0).map(openEdge)
  const setEdge = (c: number, r: number, e: Edge) => { rightEdges[r * (COLS - 1) + c] = e }

  // walls on row 3 boundaries (col 0|1 and col 4|5)
  setEdge(0, 3, wallEdge())
  setEdge(4, 3, wallEdge())

  return { id: 0, name: 'TEST ARENA', cols: COLS, rows: ROWS, cells, rightEdges }
}
