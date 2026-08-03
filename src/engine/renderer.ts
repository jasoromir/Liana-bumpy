import { CELL_W, CELL_H, COLS, ROWS, TOP_HUD, BOT_HUD, VIEW_W, VIEW_H, PALETTE } from './constants'
import type { World } from './world'
import type { Bumpy } from './bumpy'
import type { Cell, Edge, FloorKind, FruitKind } from '../levels/types'

export class Renderer {
  private ctx: CanvasRenderingContext2D
  private starField: Array<{ x: number; y: number; bright: boolean; cross: boolean }>

  constructor(canvas: HTMLCanvasElement) {
    const ctx = canvas.getContext('2d')
    if (!ctx) throw new Error('2d context not available')
    this.ctx = ctx
    this.ctx.imageSmoothingEnabled = false
    this.starField = this.makeStars(70)
  }

  private makeStars(n: number) {
    const stars = []
    for (let i = 0; i < n; i++) {
      const x = ((i * 73 + 13) % VIEW_W)
      const y = TOP_HUD + (((i * 137) + 47) % (ROWS * CELL_H - 16)) + 4
      stars.push({ x, y, bright: i % 6 === 0, cross: i % 11 === 0 })
    }
    return stars
  }

  clear(): void {
    this.ctx.fillStyle = PALETTE.bg
    this.ctx.fillRect(0, 0, VIEW_W, VIEW_H)
    this.drawCurtain()
    this.drawSilhouettes()
    this.drawStars()
  }

  private drawCurtain(): void {
    // top stripes
    for (let x = 0; x < VIEW_W; x += 6) {
      this.ctx.fillStyle = (x / 6) % 2 === 0 ? PALETTE.bg_stripe_a : PALETTE.bg_stripe_b
      this.ctx.fillRect(x, 0, 6, TOP_HUD)
    }
    // scalloped red frill underneath
    this.ctx.fillStyle = PALETTE.curtain_red
    for (let x = 0; x < VIEW_W; x += 8) {
      this.ctx.fillRect(x, TOP_HUD, 6, 2)
      this.ctx.fillRect(x + 1, TOP_HUD + 2, 4, 1)
    }
    this.ctx.fillStyle = PALETTE.curtain_red_dark
    this.ctx.fillRect(0, TOP_HUD + 3, VIEW_W, 1)
  }

  private drawSilhouettes(): void {
    // Two big bears at left and right of play area, dim
    const playH = ROWS * CELL_H
    const yBase = TOP_HUD
    this.drawTeddySilhouette(8, yBase + playH * 0.32, 64, playH * 0.66)
    this.drawTeddySilhouette(VIEW_W - 72, yBase + playH * 0.34, 64, playH * 0.62)
    // Hot air balloon center-back
    this.drawBalloonSilhouette(VIEW_W / 2 - 26, yBase + 4, 52, playH * 0.55)
  }

  private drawTeddySilhouette(x: number, y: number, w: number, h: number): void {
    this.ctx.fillStyle = PALETTE.decor
    // body (big oval-ish)
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.5, y + h * 0.62, w * 0.42, h * 0.42, 0, 0, Math.PI * 2)
    this.ctx.fill()
    // head
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.5, y + h * 0.22, w * 0.32, h * 0.26, 0, 0, Math.PI * 2)
    this.ctx.fill()
    // ears
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.28, y + h * 0.06, w * 0.13, h * 0.13, 0, 0, Math.PI * 2)
    this.ctx.ellipse(x + w * 0.72, y + h * 0.06, w * 0.13, h * 0.13, 0, 0, Math.PI * 2)
    this.ctx.fill()
    // muzzle (slightly lighter)
    this.ctx.fillStyle = PALETTE.decor_dark
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.5, y + h * 0.3, w * 0.13, h * 0.1, 0, 0, Math.PI * 2)
    this.ctx.fill()
  }

  private drawBalloonSilhouette(x: number, y: number, w: number, h: number): void {
    this.ctx.fillStyle = PALETTE.decor
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.5, y + h * 0.3, w * 0.5, h * 0.4, 0, 0, Math.PI * 2)
    this.ctx.fill()
    this.ctx.beginPath()
    this.ctx.ellipse(x + w * 0.5, y + h * 0.55, w * 0.34, h * 0.18, 0, 0, Math.PI * 2)
    this.ctx.fill()
    this.ctx.fillRect(x + w * 0.4, y + h * 0.78, w * 0.2, h * 0.12)
    this.ctx.fillStyle = PALETTE.decor_dark
    this.ctx.fillRect(x + w * 0.42, y + h * 0.66, 1, h * 0.16)
    this.ctx.fillRect(x + w * 0.58, y + h * 0.66, 1, h * 0.16)
  }

  private drawStars(): void {
    for (const s of this.starField) {
      this.ctx.fillStyle = s.bright ? PALETTE.star_bright : PALETTE.star
      if (s.cross) {
        this.ctx.fillRect(s.x, s.y, 1, 1)
        this.ctx.fillRect(s.x - 1, s.y, 1, 1)
        this.ctx.fillRect(s.x + 1, s.y, 1, 1)
        this.ctx.fillRect(s.x, s.y - 1, 1, 1)
        this.ctx.fillRect(s.x, s.y + 1, 1, 1)
      } else {
        this.ctx.fillRect(s.x, s.y, 1, 1)
      }
    }
  }

  drawWorld(world: World): void {
    // Draw walls (between cells) first so floors overlay
    for (let r = 0; r < world.level.rows; r++) {
      for (let c = 0; c < world.level.cols - 1; c++) {
        const e = world.rightEdgeOf(c, r)
        if (e.wall) this.drawWall(c, r, e)
      }
    }
    // Draw floors and contents per cell
    for (let r = 0; r < world.level.rows; r++) {
      for (let c = 0; c < world.level.cols; c++) {
        const cell = world.cellAt(c, r)
        if (cell.floor) this.drawFloor(c, r, cell)
        if (cell.content?.kind === 'fruit') this.drawFruit(c, r, cell.content.fruit)
      }
    }
    if (world.exitOpen && world.exitPos) {
      this.drawExit(world.exitPos.c, world.exitPos.r)
    }
  }

  private cellRect(c: number, r: number) {
    return { x: c * CELL_W, y: TOP_HUD + r * CELL_H, w: CELL_W, h: CELL_H }
  }

  private drawFloor(c: number, r: number, cell: Cell): void {
    const { x, y, w, h } = this.cellRect(c, r)
    const floor = cell.floor!

    // floor bar lives in the bottom slice of the cell
    const barH = 7
    const barY = y + h - barH

    if (floor === 'spike') {
      // serrated spike row
      this.drawSpike(x, barY, w)
      return
    }

    if (floor === 'green') {
      const dur = cell.floorDurability ?? 4
      if (dur <= 0) return
      const frac = dur / 4
      const innerW = w * frac
      const innerX = x + (w - innerW) / 2
      this.drawBar(innerX, barY, innerW, barH, PALETTE.green, PALETTE.green_top, PALETTE.green_under)
      return
    }

    if (floor === 'brick') {
      if (cell.floorBroken) return
      this.drawBrick(x, barY, w, barH)
      return
    }

    if (floor === 'bumper') {
      this.drawBumper(x, y, w, h)
      return
    }

    if (floor === 'cloud') {
      this.drawCloud(x, barY - 4, w, barH + 4)
      return
    }

    if (floor.startsWith('arrow_')) {
      this.drawBar(x, barY, w, barH, PALETTE.arrow, PALETTE.arrow_top, PALETTE.bumpy_face_shadow)
      this.drawArrowGlyph(x, barY, w, barH, floor)
      return
    }

    if (floor === 'ice') {
      this.drawBar(x, barY, w, barH, PALETTE.ice, PALETTE.ice_top, PALETTE.ice_under)
      // sparkles
      this.ctx.fillStyle = PALETTE.ice_top
      this.ctx.fillRect(x + 6, barY + 3, 1, 1)
      this.ctx.fillRect(x + w - 10, barY + 4, 1, 1)
      return
    }

    if (floor === 'honey') {
      this.drawBar(x, barY, w, barH, PALETTE.honey, PALETTE.honey_top, PALETTE.honey_under)
      // drips
      this.ctx.fillStyle = PALETTE.honey
      this.ctx.fillRect(x + 6, barY + barH, 2, 3)
      this.ctx.fillRect(x + 18, barY + barH, 2, 4)
      this.ctx.fillRect(x + 30, barY + barH, 2, 2)
      return
    }

    // default: red
    this.drawBar(x, barY, w, barH, PALETTE.red, PALETTE.red_top, PALETTE.red_under)
  }

  private drawBar(x: number, y: number, w: number, h: number, body: string, top: string, under: string): void {
    this.ctx.fillStyle = body
    this.ctx.fillRect(x, y, w, h)
    this.ctx.fillStyle = top
    this.ctx.fillRect(x, y, w, 2)
    this.ctx.fillStyle = under
    this.ctx.fillRect(x, y + h - 1, w, 1)
  }

  private drawSpike(x: number, y: number, w: number): void {
    // baseline
    this.ctx.fillStyle = PALETTE.spike_under
    this.ctx.fillRect(x, y + 6, w, 1)
    // teeth
    const teeth = Math.max(1, Math.floor(w / 6))
    const tw = w / teeth
    for (let i = 0; i < teeth; i++) {
      const cx = x + i * tw + tw / 2
      this.ctx.fillStyle = PALETTE.spike
      this.ctx.beginPath()
      this.ctx.moveTo(cx - tw / 2 + 1, y + 7)
      this.ctx.lineTo(cx, y - 2)
      this.ctx.lineTo(cx + tw / 2 - 1, y + 7)
      this.ctx.closePath()
      this.ctx.fill()
      // highlight
      this.ctx.fillStyle = PALETTE.spike_top
      this.ctx.beginPath()
      this.ctx.moveTo(cx - 1, y + 6)
      this.ctx.lineTo(cx, y - 2)
      this.ctx.lineTo(cx + 1, y + 6)
      this.ctx.closePath()
      this.ctx.fill()
    }
  }

  private drawBumper(x: number, y: number, w: number, h: number): void {
    // single big triangle filling cell, point up
    this.ctx.fillStyle = PALETTE.bumper
    this.ctx.beginPath()
    this.ctx.moveTo(x + 3, y + h - 3)
    this.ctx.lineTo(x + w / 2, y + 6)
    this.ctx.lineTo(x + w - 3, y + h - 3)
    this.ctx.closePath()
    this.ctx.fill()
    this.ctx.fillStyle = PALETTE.bumper_top
    this.ctx.beginPath()
    this.ctx.moveTo(x + 8, y + h - 6)
    this.ctx.lineTo(x + w / 2, y + 10)
    this.ctx.lineTo(x + w - 8, y + h - 6)
    this.ctx.closePath()
    this.ctx.fill()
    this.ctx.fillStyle = PALETTE.bumper_under
    this.ctx.fillRect(x + 3, y + h - 3, w - 6, 1)
  }

  private drawCloud(x: number, y: number, w: number, h: number): void {
    this.ctx.fillStyle = PALETTE.cloud
    const lobes = 4
    for (let i = 0; i <= lobes; i++) {
      const cx = x + (i / lobes) * w
      this.ctx.beginPath()
      this.ctx.arc(cx, y + h * 0.6, h * 0.55, 0, Math.PI * 2)
      this.ctx.fill()
    }
    this.ctx.fillStyle = PALETTE.cloud_top
    this.ctx.fillRect(x + 4, y + 1, w - 8, 1)
  }

  private drawBrick(x: number, y: number, w: number, h: number): void {
    this.ctx.fillStyle = PALETTE.brick
    this.ctx.fillRect(x, y, w, h)
    this.ctx.fillStyle = PALETTE.brick_mortar
    // horizontal mortar
    this.ctx.fillRect(x, y + Math.floor(h / 2), w, 1)
    // vertical mortar staggered
    const cols = 3
    const cw = w / cols
    for (let i = 1; i < cols; i++) this.ctx.fillRect(Math.round(x + i * cw), y, 1, Math.floor(h / 2))
    for (let i = 0; i < cols; i++) {
      const ox = Math.round(x + i * cw + cw / 2)
      this.ctx.fillRect(ox, y + Math.floor(h / 2), 1, h - Math.floor(h / 2))
    }
    this.ctx.fillStyle = PALETTE.brick_top
    this.ctx.fillRect(x, y, w, 1)
  }

  private drawArrowGlyph(x: number, y: number, w: number, h: number, dir: FloorKind): void {
    this.ctx.fillStyle = PALETTE.arrow_glyph
    const cx = x + w / 2
    const cy = y + h / 2
    if (dir === 'arrow_down') this.drawTriangle(cx, cy + 1, 4, 'down')
    else if (dir === 'arrow_up') this.drawTriangle(cx, cy - 1, 4, 'up')
    else if (dir === 'arrow_left') this.drawTriangle(cx, cy, 4, 'left')
    else if (dir === 'arrow_right') this.drawTriangle(cx, cy, 4, 'right')
  }

  private drawTriangle(cx: number, cy: number, size: number, dir: 'up' | 'down' | 'left' | 'right'): void {
    this.ctx.beginPath()
    if (dir === 'down') {
      this.ctx.moveTo(cx - size, cy - size)
      this.ctx.lineTo(cx + size, cy - size)
      this.ctx.lineTo(cx, cy + size)
    } else if (dir === 'up') {
      this.ctx.moveTo(cx - size, cy + size)
      this.ctx.lineTo(cx + size, cy + size)
      this.ctx.lineTo(cx, cy - size)
    } else if (dir === 'left') {
      this.ctx.moveTo(cx + size, cy - size)
      this.ctx.lineTo(cx + size, cy + size)
      this.ctx.lineTo(cx - size, cy)
    } else if (dir === 'right') {
      this.ctx.moveTo(cx - size, cy - size)
      this.ctx.lineTo(cx - size, cy + size)
      this.ctx.lineTo(cx + size, cy)
    }
    this.ctx.closePath()
    this.ctx.fill()
  }

  private drawWall(c: number, r: number, edge: Edge): void {
    // Draws a vertical wall on the right edge of cell (c, r) — i.e., the boundary x = (c+1)*CELL_W
    const x = (c + 1) * CELL_W - 2
    const y = TOP_HUD + r * CELL_H + 2
    const w = 4
    const h = CELL_H - 4
    if (edge.wall === 'gate') {
      this.ctx.fillStyle = edge.gateOpen ? PALETTE.gate_open : PALETTE.gate_closed
      this.ctx.fillRect(x, y, w, h)
      // segments to suggest a gate
      this.ctx.fillStyle = PALETTE.arrow_top
      for (let i = 0; i < 4; i++) this.ctx.fillRect(x, y + i * 8 + 2, w, 2)
    } else {
      this.ctx.fillStyle = PALETTE.wall
      this.ctx.fillRect(x, y, w, h)
      this.ctx.fillStyle = PALETTE.wall_top
      this.ctx.fillRect(x, y, w, 1)
    }
  }

  private drawFruit(c: number, r: number, kind: FruitKind): void {
    const { x, y, w, h } = this.cellRect(c, r)
    const cx = x + w / 2
    const cy = y + h / 2 - 2
    switch (kind) {
      case 'strawberry':
        this.ctx.fillStyle = PALETTE.fruit_red
        this.ctx.beginPath()
        this.ctx.moveTo(cx - 5, cy - 2)
        this.ctx.quadraticCurveTo(cx, cy + 8, cx + 5, cy - 2)
        this.ctx.quadraticCurveTo(cx, cy - 5, cx - 5, cy - 2)
        this.ctx.fill()
        this.ctx.fillStyle = PALETTE.fruit_green
        this.ctx.fillRect(cx - 4, cy - 6, 8, 2)
        this.ctx.fillRect(cx - 1, cy - 8, 2, 2)
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx - 2, cy + 1, 1, 1)
        this.ctx.fillRect(cx + 1, cy + 3, 1, 1)
        break
      case 'cake':
        this.ctx.fillStyle = PALETTE.fruit_orange
        this.ctx.fillRect(cx - 6, cy, 12, 6)
        this.ctx.fillStyle = PALETTE.fruit_pink
        this.ctx.fillRect(cx - 6, cy - 2, 12, 2)
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx - 1, cy - 6, 2, 4)
        this.ctx.fillStyle = PALETTE.fruit_red
        this.ctx.fillRect(cx, cy - 8, 1, 2)
        break
      case 'icecream':
        this.ctx.fillStyle = PALETTE.fruit_brown
        this.ctx.beginPath()
        this.ctx.moveTo(cx - 4, cy - 1)
        this.ctx.lineTo(cx + 4, cy - 1)
        this.ctx.lineTo(cx, cy + 7)
        this.ctx.fill()
        this.ctx.fillStyle = PALETTE.fruit_white
        this.ctx.beginPath()
        this.ctx.arc(cx, cy - 4, 5, 0, Math.PI * 2)
        this.ctx.fill()
        this.ctx.fillStyle = PALETTE.fruit_red
        this.ctx.fillRect(cx - 1, cy - 9, 2, 2)
        break
      case 'lollipop':
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx, cy, 1, 7)
        this.ctx.fillStyle = PALETTE.fruit_pink
        this.ctx.beginPath()
        this.ctx.arc(cx, cy - 3, 4, 0, Math.PI * 2)
        this.ctx.fill()
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx - 2, cy - 4, 1, 1)
        break
      case 'drum':
        this.ctx.fillStyle = PALETTE.fruit_red
        this.ctx.fillRect(cx - 6, cy - 3, 12, 7)
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx - 6, cy - 3, 12, 1)
        this.ctx.fillRect(cx - 6, cy + 3, 12, 1)
        this.ctx.fillStyle = PALETTE.bumpy_features
        this.ctx.fillRect(cx - 4, cy - 1, 1, 2)
        this.ctx.fillRect(cx + 3, cy - 1, 1, 2)
        break
      case 'lantern':
        this.ctx.fillStyle = PALETTE.fruit_orange
        this.ctx.fillRect(cx - 4, cy - 4, 8, 7)
        this.ctx.fillStyle = PALETTE.fruit_yellow
        this.ctx.fillRect(cx - 3, cy - 2, 6, 3)
        this.ctx.fillStyle = PALETTE.bumpy_features
        this.ctx.fillRect(cx - 1, cy - 6, 2, 1)
        break
      case 'cherry':
      default:
        this.ctx.fillStyle = PALETTE.fruit_red
        this.ctx.beginPath()
        this.ctx.arc(cx - 2, cy + 2, 3, 0, Math.PI * 2)
        this.ctx.arc(cx + 3, cy + 2, 3, 0, Math.PI * 2)
        this.ctx.fill()
        this.ctx.fillStyle = PALETTE.fruit_green
        this.ctx.fillRect(cx - 1, cy - 4, 1, 6)
        this.ctx.fillRect(cx + 2, cy - 4, 1, 6)
        break
    }
  }

  private drawExit(c: number, r: number): void {
    const { x, y, w, h } = this.cellRect(c, r)
    const cx = x + w / 2
    const cy = y + h / 2 - 4
    this.ctx.fillStyle = PALETTE.exit_outer
    this.ctx.beginPath()
    this.ctx.arc(cx, cy, 11, 0, Math.PI * 2)
    this.ctx.fill()
    this.ctx.fillStyle = PALETTE.exit_mid
    this.ctx.beginPath()
    this.ctx.arc(cx, cy, 8, 0, Math.PI * 2)
    this.ctx.fill()
    this.ctx.fillStyle = PALETTE.exit_inner
    this.ctx.beginPath()
    this.ctx.arc(cx, cy, 4, 0, Math.PI * 2)
    this.ctx.fill()
    this.ctx.fillStyle = PALETTE.bg
    this.ctx.beginPath()
    this.ctx.arc(cx, cy, 2, 0, Math.PI * 2)
    this.ctx.fill()
  }

  drawBumpy(b: Bumpy): void {
    const v = b.visualPos()
    const r = 10 * v.squash
    const stretchY = r
    const stretchX = 10 / Math.max(0.1, v.squash) * 0.95

    if (b.isDead) {
      this.ctx.fillStyle = PALETTE.bumpy_dying
      this.ctx.beginPath()
      this.ctx.ellipse(v.x, v.y, stretchX, stretchY, 0, 0, Math.PI * 2)
      this.ctx.fill()
      return
    }

    // shadow on the floor of his current cell
    const cellBottom = TOP_HUD + (b.r + 1) * CELL_H - 7
    this.ctx.fillStyle = 'rgba(0,0,0,0.3)'
    this.ctx.beginPath()
    this.ctx.ellipse(v.x, cellBottom, 7, 1.5, 0, 0, Math.PI * 2)
    this.ctx.fill()

    // body
    this.ctx.fillStyle = PALETTE.bumpy_face
    this.ctx.beginPath()
    this.ctx.ellipse(v.x, v.y, stretchX, stretchY, 0, 0, Math.PI * 2)
    this.ctx.fill()

    // highlight
    this.ctx.fillStyle = PALETTE.bumpy_face_light
    this.ctx.beginPath()
    this.ctx.arc(v.x - 3, v.y - 3, 2.5, 0, Math.PI * 2)
    this.ctx.fill()

    // eyes
    const mood = b.faceMood
    const eyeOffset = b.facing === 1 ? 0.5 : -0.5
    this.ctx.fillStyle = PALETTE.bumpy_eye
    this.ctx.fillRect(Math.floor(v.x - 5 + eyeOffset), Math.floor(v.y - 2), 4, 4)
    this.ctx.fillRect(Math.floor(v.x + 1 + eyeOffset), Math.floor(v.y - 2), 4, 4)
    this.ctx.fillStyle = PALETTE.bumpy_features
    if (mood === 'shock') {
      this.ctx.fillRect(Math.floor(v.x - 4 + eyeOffset), Math.floor(v.y - 1), 2, 2)
      this.ctx.fillRect(Math.floor(v.x + 2 + eyeOffset), Math.floor(v.y - 1), 2, 2)
    } else {
      this.ctx.fillRect(Math.floor(v.x - 4 + eyeOffset), Math.floor(v.y - 1), 2, 3)
      this.ctx.fillRect(Math.floor(v.x + 2 + eyeOffset), Math.floor(v.y - 1), 2, 3)
    }
    // mouth
    if (mood === 'happy') {
      this.ctx.fillRect(Math.floor(v.x - 2), Math.floor(v.y + 4), 4, 1)
      this.ctx.fillRect(Math.floor(v.x - 3), Math.floor(v.y + 3), 1, 1)
      this.ctx.fillRect(Math.floor(v.x + 2), Math.floor(v.y + 3), 1, 1)
    } else if (mood === 'worried') {
      this.ctx.fillRect(Math.floor(v.x - 2), Math.floor(v.y + 4), 4, 1)
      this.ctx.fillRect(Math.floor(v.x - 3), Math.floor(v.y + 5), 1, 1)
      this.ctx.fillRect(Math.floor(v.x + 2), Math.floor(v.y + 5), 1, 1)
    } else if (mood === 'shock') {
      this.ctx.fillStyle = PALETTE.bumpy_features
      this.ctx.fillRect(Math.floor(v.x - 1), Math.floor(v.y + 3), 3, 3)
    }
  }

  drawHud(world: World, moves: number, levelName: string): void {
    // top: name centered above curtain (small)
    this.ctx.fillStyle = PALETTE.text
    this.ctx.font = '8px monospace'
    this.ctx.textBaseline = 'top'
    this.ctx.textAlign = 'left'
    this.ctx.fillText(levelName, 4, 4)

    // bottom HUD bar
    const y = VIEW_H - BOT_HUD
    this.ctx.fillStyle = PALETTE.hud_bar
    this.ctx.fillRect(0, y, VIEW_W, BOT_HUD)
    this.ctx.fillStyle = PALETTE.hud_bar_top
    this.ctx.fillRect(0, y, VIEW_W, 2)
    this.ctx.fillStyle = PALETTE.fruit_yellow
    this.ctx.fillText(`FRUIT  ${world.fruitsRemaining}`, 6, y + 6)
    this.ctx.fillStyle = PALETTE.text
    this.ctx.fillText(`MOVES ${moves}`, VIEW_W - 80, y + 6)
  }

  drawCenteredText(text: string, y: number, color: string = PALETTE.text): void {
    this.ctx.fillStyle = color
    this.ctx.font = '8px monospace'
    this.ctx.textBaseline = 'top'
    this.ctx.textAlign = 'center'
    this.ctx.fillText(text, VIEW_W / 2, y)
    this.ctx.textAlign = 'left'
  }

  void(): void { /* keep COLS/ROWS imports referenced when unused elsewhere */ void COLS; void ROWS }
}
