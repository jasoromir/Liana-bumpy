import { Renderer } from './renderer'
import { Input } from './input'
import { World } from './world'
import { Bumpy } from './bumpy'
import { testArena } from '../levels/test-arena'
import type { Level } from '../levels/types'

export class Game {
  private renderer: Renderer
  private input: Input
  private world: World
  private bumpy: Bumpy
  private lastTime = 0
  private running = false
  private moves = 0

  constructor(canvas: HTMLCanvasElement, level: Level = testArena()) {
    this.renderer = new Renderer(canvas)
    this.input = new Input()
    this.world = new World(level)
    this.bumpy = new Bumpy(this.world, this.input)
  }

  start(): void {
    this.running = true
    requestAnimationFrame(this.loop)
  }

  stop(): void { this.running = false }

  private loop = (time: number): void => {
    if (!this.running) return
    const dt = Math.min(0.05, (time - this.lastTime) / 1000 || 0)
    this.lastTime = time
    this.update(dt)
    this.render()
    requestAnimationFrame(this.loop)
  }

  private update(dt: number): void {
    if (this.input.wasPressed('left') || this.input.wasPressed('right') || this.input.wasPressed('jump')) {
      this.moves++
    }
    this.bumpy.update(dt)
    if (this.bumpy.isDead && this.bumpy.phase.type === 'dead' && this.bumpy.phase.t > 900) {
      this.world = new World(this.world.level)
      this.bumpy = new Bumpy(this.world, this.input)
      this.moves = 0
    }
    this.input.frameAdvance()
  }

  private render(): void {
    this.renderer.clear()
    this.renderer.drawWorld(this.world)
    this.renderer.drawBumpy(this.bumpy)
    this.renderer.drawHud(this.world, this.moves, this.world.level.name)
    if (this.bumpy.hasWon) {
      this.renderer.drawCenteredText('LEVEL CLEAR', 100)
      this.renderer.drawCenteredText(`MOVES ${this.moves}`, 116)
    }
  }
}
