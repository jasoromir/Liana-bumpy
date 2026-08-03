export type Key = 'left' | 'right' | 'up' | 'down' | 'jump' | 'action'

const KEY_MAP: Record<string, Key> = {
  ArrowLeft: 'left',
  ArrowRight: 'right',
  ArrowUp: 'up',
  ArrowDown: 'down',
  Space: 'jump',
  Enter: 'action',
  KeyZ: 'jump',
  KeyX: 'action',
}

export class Input {
  private down = new Set<Key>()
  private pressed = new Set<Key>()
  private released = new Set<Key>()

  constructor() {
    window.addEventListener('keydown', (e) => {
      const k = KEY_MAP[e.code]
      if (!k) return
      if (!this.down.has(k)) this.pressed.add(k)
      this.down.add(k)
      e.preventDefault()
    })
    window.addEventListener('keyup', (e) => {
      const k = KEY_MAP[e.code]
      if (!k) return
      this.down.delete(k)
      this.released.add(k)
      e.preventDefault()
    })
  }

  isDown(k: Key): boolean { return this.down.has(k) }
  wasPressed(k: Key): boolean { return this.pressed.has(k) }
  wasReleased(k: Key): boolean { return this.released.has(k) }

  frameAdvance(): void {
    this.pressed.clear()
    this.released.clear()
  }
}
