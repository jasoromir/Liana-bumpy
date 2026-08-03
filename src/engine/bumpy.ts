import { BOUNCE_MS, HOP_MS, JUMP_RISE_MS, FALL_MS, CELL_W, CELL_H, TOP_HUD, BOUNCE_HEIGHT } from './constants'
import type { World } from './world'
import type { Input } from './input'
import type { FloorKind } from '../levels/types'

// Bumpy state machine. Cell-based.
//   Bumpy always occupies one cell (c, r).
//   Phase = what he's doing inside or transitioning out of that cell.
//   On each phase end, we re-evaluate floor and apply tile rules.

export type Phase =
  | { type: 'bouncing'; t: number }                              // oscillating in place on cell floor
  | { type: 'hopping'; t: number; fromC: number; toC: number }   // arc-hop one cell sideways
  | { type: 'rising'; t: number; toC?: number }                  // ascending one row; toC = mid-jump shifted col
  | { type: 'falling'; t: number; toC?: number }                 // descending one row
  | { type: 'stuck'; t: number }                                 // honey
  | { type: 'dead'; t: number }
  | { type: 'won'; t: number }

export class Bumpy {
  c = 0
  r = 0
  phase: Phase = { type: 'bouncing', t: 0 }
  facing: 1 | -1 = 1
  jumpShiftUsed = false
  slideDir: 0 | 1 | -1 = 0   // active ice slide, persists across cells

  constructor(public world: World, public input: Input) {
    this.respawn()
  }

  respawn(): void {
    this.c = this.world.spawnPos.c
    this.r = this.world.spawnPos.r
    this.facing = 1
    this.jumpShiftUsed = false
    this.slideDir = 0
    // start by re-evaluating: if no floor, fall
    this.beginCell()
  }

  get isDead(): boolean { return this.phase.type === 'dead' }
  get hasWon(): boolean { return this.phase.type === 'won' }

  update(dt: number): void {
    const dtMs = dt * 1000
    switch (this.phase.type) {
      case 'bouncing': this.tickBouncing(dtMs); break
      case 'hopping':  this.tickHopping(dtMs); break
      case 'rising':   this.tickRising(dtMs); break
      case 'falling':  this.tickFalling(dtMs); break
      case 'stuck':    this.tickStuck(dtMs); break
      case 'dead':
      case 'won':      this.phase.t += dtMs; break
    }
  }

  // ----- phase logic -----

  // Called whenever Bumpy newly occupies a cell.
  private beginCell(): void {
    const floor = this.world.effectiveFloor(this.c, this.r + 1) // cell BELOW his current cell? No — see note
    // Wait: model is "Bumpy occupies cell (c,r); his platform is the FLOOR of cell (c,r)".
    const cellFloor = this.world.effectiveFloor(this.c, this.r)
    // collect fruit in the cell we just entered
    this.world.collectFruit(this.c, this.r)
    // exit?
    if (this.world.exitOpen && this.world.exitPos &&
        this.c === this.world.exitPos.c && this.r === this.world.exitPos.r) {
      this.phase = { type: 'won', t: 0 }
      return
    }

    if (!cellFloor) {
      // no floor here → fall to next row
      this.phase = { type: 'falling', t: 0 }
      return
    }

    // Apply landing-on-floor effects
    if (cellFloor === 'spike') { this.die(); return }
    if (cellFloor === 'green') this.world.decayGreen(this.c, this.r)
    if (cellFloor === 'honey') {
      this.phase = { type: 'stuck', t: 0 }
      this.slideDir = 0
      return
    }
    if (cellFloor === 'bumper') {
      // reverse slide direction; if no active slide, just face other way
      if (this.slideDir !== 0) this.slideDir = (-this.slideDir) as 1 | -1
      else this.facing = (this.facing === 1 ? -1 : 1)
    }

    this.phase = { type: 'bouncing', t: 0 }
    this.jumpShiftUsed = false
    void floor // unused
  }

  private tickBouncing(dtMs: number): void {
    if (this.phase.type !== 'bouncing') return
    this.phase.t += dtMs

    // jump = highest priority
    if (this.input.wasPressed('jump')) {
      this.startRise()
      return
    }

    // sample direction; on completing one bounce, commit
    if (this.phase.t >= BOUNCE_MS) {
      this.phase.t -= BOUNCE_MS
      this.handleBounceLanding()
    }
  }

  private handleBounceLanding(): void {
    const cellFloor = this.world.effectiveFloor(this.c, this.r)

    // floor decay/effects on each subsequent bounce
    if (cellFloor === 'green') this.world.decayGreen(this.c, this.r)
    if (cellFloor === 'spike') { this.die(); return }
    if (!cellFloor) {
      this.phase = { type: 'falling', t: 0 }
      return
    }

    // ice slide carries
    if (cellFloor === 'ice' && this.slideDir !== 0) {
      this.tryHop(this.slideDir)
      return
    }

    // sample input
    const dir = this.readDir()
    if (dir !== 0) {
      this.facing = dir
      if (cellFloor === 'ice') this.slideDir = dir
      this.tryHop(dir)
    } else {
      this.slideDir = 0
    }
  }

  private readDir(): 0 | 1 | -1 {
    if (this.input.isDown('left'))  return -1
    if (this.input.isDown('right')) return 1
    return 0
  }

  private tryHop(dir: 1 | -1): void {
    const toC = this.c + dir
    if (!this.world.canCrossHorizontal(this.c, toC, this.r)) {
      // blocked by wall — bumper-like soft halt? for ice, kill the slide
      this.slideDir = 0
      this.phase = { type: 'bouncing', t: 0 }
      return
    }
    // toggle gates if any
    const c = Math.min(this.c, toC)
    const edge = this.world.rightEdgeOf(c, this.r)
    if (edge.wall === 'gate') this.world.toggleGate(this.c, toC, this.r)
    this.phase = { type: 'hopping', t: 0, fromC: this.c, toC }
  }

  private tickHopping(dtMs: number): void {
    if (this.phase.type !== 'hopping') return
    this.phase.t += dtMs
    if (this.phase.t >= HOP_MS) {
      this.c = this.phase.toC
      this.beginCell()
    }
  }

  private startRise(): void {
    // can he rise into the cell above? floor of (c, r-1) is the ceiling between (c,r-1) and (c,r).
    // If solid (red/ice/honey/bumper/etc.), bonk — fall instead.
    if (this.r === 0) {
      // already at top — small bonk, just bounce
      return
    }
    const above = this.world.effectiveFloor(this.c, this.r - 1)
    if (above === 'brick') {
      const cell = this.world.cellAt(this.c, this.r - 1)
      if (!cell.floorBroken) {
        this.world.hitBrick(this.c, this.r - 1)
      }
    } else if (above === 'arrow_up') {
      // pass-through upward — fine
    } else if (above) {
      // solid floor above → bonk, fall back (or just keep bouncing)
      return
    }
    this.phase = { type: 'rising', t: 0 }
    this.jumpShiftUsed = false
  }

  private tickRising(dtMs: number): void {
    if (this.phase.type !== 'rising') return
    this.phase.t += dtMs

    // mid-jump shift (once)
    if (!this.jumpShiftUsed) {
      const dir = this.readDir()
      if (dir !== 0 && this.world.canCrossHorizontal(this.c, this.c + dir, this.r - 1)) {
        // shift commits to a new column at the destination row
        this.phase.toC = this.c + dir
        this.facing = dir
        this.jumpShiftUsed = true
      }
    }

    // cancel by jump or down
    if (this.input.wasPressed('jump') || this.input.wasPressed('down')) {
      // turn into fall from current visual position — abort rise: stay in row r
      this.phase = { type: 'falling', t: 0 }
      return
    }

    if (this.phase.t >= JUMP_RISE_MS) {
      const newC = this.phase.toC ?? this.c
      this.c = newC
      this.r -= 1
      // continue rising if jump still down
      if (this.input.isDown('jump')) {
        this.startRise()
      } else {
        this.beginCell()
      }
    }
  }

  private tickFalling(dtMs: number): void {
    if (this.phase.type !== 'falling') return
    this.phase.t += dtMs

    // free side-shift while falling (no token, reactive)
    if (this.phase.toC === undefined) {
      const dir = this.readDir()
      if (dir !== 0 && this.world.canCrossHorizontal(this.c, this.c + dir, this.r + 1)) {
        this.phase.toC = this.c + dir
        this.facing = dir
      }
    }

    if (this.phase.t >= FALL_MS) {
      const newC = this.phase.toC ?? this.c
      this.c = newC
      this.r += 1
      if (this.r >= this.world.level.rows) { this.die(); return }
      this.beginCell()
    }
  }

  private tickStuck(dtMs: number): void {
    if (this.phase.type !== 'stuck') return
    this.phase.t += dtMs
    const dir = this.readDir()
    if (dir !== 0) {
      this.tryHop(dir)
    }
  }

  private die(): void { this.phase = { type: 'dead', t: 0 } }

  // ----- visual position for renderer -----
  // Returns the screen pixel center where Bumpy should be drawn.
  visualPos(): { x: number; y: number; squash: number } {
    const cellLeft = (c: number) => c * CELL_W
    const cellTop = (r: number) => TOP_HUD + r * CELL_H
    const baseX = cellLeft(this.c) + CELL_W / 2
    const baseY = cellTop(this.r) + CELL_H - BOUNCE_HEIGHT - 2  // resting on floor (visual)

    let x = baseX
    let y = baseY
    let squash = 1

    if (this.phase.type === 'bouncing') {
      const t = this.phase.t / BOUNCE_MS
      const h = Math.sin(t * Math.PI)
      y -= h * BOUNCE_HEIGHT * 1.6
      squash = 1 - 0.15 * (1 - h)
    } else if (this.phase.type === 'hopping') {
      const t = this.phase.t / HOP_MS
      const fx = cellLeft(this.phase.fromC) + CELL_W / 2
      const tx = cellLeft(this.phase.toC) + CELL_W / 2
      x = fx + (tx - fx) * t
      const h = Math.sin(t * Math.PI)
      y -= h * BOUNCE_HEIGHT * 1.6
    } else if (this.phase.type === 'rising') {
      // Bumpy is between row r and row r-1. He may have shifted columns.
      const t = this.phase.t / JUMP_RISE_MS
      const fromY = cellTop(this.r) + CELL_H - BOUNCE_HEIGHT - 2
      const toY = cellTop(this.r - 1) + CELL_H - BOUNCE_HEIGHT - 2
      y = fromY + (toY - fromY) * t
      const fromC = this.c
      const toC = this.phase.toC ?? this.c
      x = cellLeft(fromC) + CELL_W / 2 + (cellLeft(toC) - cellLeft(fromC)) * t
    } else if (this.phase.type === 'falling') {
      const t = this.phase.t / FALL_MS
      const fromY = cellTop(this.r) + CELL_H - BOUNCE_HEIGHT - 2
      const toY = cellTop(this.r + 1) + CELL_H - BOUNCE_HEIGHT - 2
      y = fromY + (toY - fromY) * t
      const fromC = this.c
      const toC = this.phase.toC ?? this.c
      x = cellLeft(fromC) + CELL_W / 2 + (cellLeft(toC) - cellLeft(fromC)) * t
    } else if (this.phase.type === 'dead') {
      const t = Math.min(1, this.phase.t / 700)
      y -= Math.sin(t * Math.PI) * CELL_H * 0.7
      x += (t - 0.5) * 8
      squash = 1 - 0.4 * t
    } else if (this.phase.type === 'won') {
      const t = Math.min(1, this.phase.t / 600)
      squash = 1 - t
    } else if (this.phase.type === 'stuck') {
      const wob = Math.sin((this.phase.t / 200) * Math.PI * 2)
      x += wob * 1
    }

    return { x, y, squash }
  }

  get faceMood(): 'happy' | 'worried' | 'shock' | 'dead' {
    if (this.phase.type === 'dead') return 'dead'
    if (this.phase.type === 'falling') return 'shock'
    if (this.phase.type === 'stuck') return 'worried'
    return 'happy'
  }

  // For HUD/debug
  floorUnder(): FloorKind | null { return this.world.effectiveFloor(this.c, this.r) }
}
