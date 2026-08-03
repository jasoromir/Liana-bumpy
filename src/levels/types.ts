// Cell-based model. 8 cols × 6 rows. Adjacent cells share edges.

export type FloorKind =
  | 'red'         // standard bouncy
  | 'ice'         // slide
  | 'bumper'      // reverses incoming horizontal direction
  | 'spike'       // deadly to land on
  | 'cloud'       // free-flight (V2 stretch)
  | 'green'       // decay timer
  | 'brick'       // breakable
  | 'arrow_up'    // pass-through upward
  | 'arrow_down'  // pass-through downward
  | 'arrow_left'  // pass-through leftward
  | 'arrow_right' // pass-through rightward
  | 'honey'       // sticky

export type WallKind = 'solid' | 'gate'

export type FruitKind = 'strawberry' | 'cake' | 'icecream' | 'lollipop' | 'drum' | 'lantern' | 'cherry'

export type ContentKind =
  | { kind: 'fruit'; fruit: FruitKind }
  | { kind: 'spawn' }
  | { kind: 'exit' }

export interface Cell {
  floor: FloorKind | null
  floorDurability?: number  // for green: starts 4, decrements per bounce on it
  floorBroken?: boolean     // for brick: true after hit
  content: ContentKind | null
}

export interface Edge {
  wall: WallKind | null
  gateOpen?: boolean
}

export interface Level {
  id: number
  name: string
  cols: number   // always 8
  rows: number   // always 6
  cells: Cell[]                  // length cols * rows
  rightEdges: Edge[]             // length (cols-1) * rows
  parMoves?: number
}

// Helpers for level authoring
export function emptyCell(): Cell { return { floor: null, content: null } }
export function floor(f: FloorKind, content: ContentKind | null = null): Cell {
  const c: Cell = { floor: f, content }
  if (f === 'green') c.floorDurability = 4
  if (f === 'brick') c.floorBroken = false
  return c
}
export function fruit(k: FruitKind = 'strawberry', f: FloorKind | null = null): Cell {
  return { floor: f, content: { kind: 'fruit', fruit: k } }
}
export function spawn(f: FloorKind | null = 'red'): Cell {
  return { floor: f, content: { kind: 'spawn' } }
}
export function exit(f: FloorKind | null = 'red'): Cell {
  return { floor: f, content: { kind: 'exit' } }
}
export function openEdge(): Edge { return { wall: null } }
export function wallEdge(): Edge { return { wall: 'solid' } }
export function gateEdge(open = true): Edge { return { wall: 'gate', gateOpen: open } }
