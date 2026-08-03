import type { Cell, Edge, FloorKind, Level } from '../levels/types'

export class World {
  level: Level
  fruitsRemaining = 0
  exitOpen = false
  exitPos: { c: number; r: number } | null = null
  spawnPos: { c: number; r: number } = { c: 0, r: 0 }

  constructor(level: Level) {
    // deep clone
    this.level = {
      ...level,
      cells: level.cells.map(c => ({ ...c })),
      rightEdges: level.rightEdges.map(e => ({ ...e })),
    }
    this.scan()
  }

  private scan(): void {
    this.fruitsRemaining = 0
    this.exitPos = null
    for (let r = 0; r < this.level.rows; r++) {
      for (let c = 0; c < this.level.cols; c++) {
        const cell = this.cellAt(c, r)
        if (cell.content?.kind === 'fruit') this.fruitsRemaining++
        if (cell.content?.kind === 'spawn') this.spawnPos = { c, r }
        if (cell.content?.kind === 'exit') this.exitPos = { c, r }
      }
    }
    this.exitOpen = this.fruitsRemaining === 0
  }

  inBounds(c: number, r: number): boolean {
    return c >= 0 && c < this.level.cols && r >= 0 && r < this.level.rows
  }

  cellAt(c: number, r: number): Cell {
    if (!this.inBounds(c, r)) return { floor: null, content: null }
    return this.level.cells[r * this.level.cols + c]
  }

  setCell(c: number, r: number, cell: Cell): void {
    if (!this.inBounds(c, r)) return
    this.level.cells[r * this.level.cols + c] = cell
  }

  // Edge between (c,r) and (c+1,r). For c in [0, cols-2].
  rightEdgeOf(c: number, r: number): Edge {
    if (c < 0 || c >= this.level.cols - 1 || r < 0 || r >= this.level.rows) {
      return { wall: 'solid' }  // out-of-bounds = solid wall
    }
    return this.level.rightEdges[r * (this.level.cols - 1) + c]
  }

  setRightEdge(c: number, r: number, e: Edge): void {
    if (c < 0 || c >= this.level.cols - 1 || r < 0 || r >= this.level.rows) return
    this.level.rightEdges[r * (this.level.cols - 1) + c] = e
  }

  // Edge between (c-1, r) and (c, r) — Bumpy's left edge.
  leftEdgeOf(c: number, r: number): Edge {
    return this.rightEdgeOf(c - 1, r)
  }

  // Can Bumpy traverse FROM (fromC, r) TO (toC, r) where toC = fromC ± 1?
  canCrossHorizontal(fromC: number, toC: number, r: number): boolean {
    if (!this.inBounds(toC, r)) return false
    const edge = toC > fromC ? this.rightEdgeOf(fromC, r) : this.leftEdgeOf(fromC, r)
    if (edge.wall === null) return true
    if (edge.wall === 'gate') return edge.gateOpen ?? false
    return false
  }

  toggleGate(fromC: number, toC: number, r: number): void {
    const c = Math.min(fromC, toC)
    const e = this.rightEdgeOf(c, r)
    if (e.wall === 'gate') {
      this.setRightEdge(c, r, { wall: 'gate', gateOpen: !e.gateOpen })
    }
  }

  // What's the effective floor of (c,r)? null if no floor or floor is broken/decayed.
  effectiveFloor(c: number, r: number): FloorKind | null {
    const cell = this.cellAt(c, r)
    if (!cell.floor) return null
    if (cell.floor === 'brick' && cell.floorBroken) return null
    if (cell.floor === 'green' && (cell.floorDurability ?? 0) <= 0) return null
    return cell.floor
  }

  hitBrick(c: number, r: number): void {
    const cell = this.cellAt(c, r)
    if (cell.floor === 'brick' && !cell.floorBroken) {
      this.setCell(c, r, { ...cell, floorBroken: true })
    }
  }

  decayGreen(c: number, r: number): void {
    const cell = this.cellAt(c, r)
    if (cell.floor === 'green') {
      const d = (cell.floorDurability ?? 4) - 1
      this.setCell(c, r, { ...cell, floorDurability: d })
    }
  }

  collectFruit(c: number, r: number): boolean {
    const cell = this.cellAt(c, r)
    if (cell.content?.kind === 'fruit') {
      this.setCell(c, r, { ...cell, content: null })
      this.fruitsRemaining--
      if (this.fruitsRemaining <= 0) this.exitOpen = true
      return true
    }
    return false
  }
}
