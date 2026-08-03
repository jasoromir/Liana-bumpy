import { generate as floors } from './draw-floors.js'
import { generate as bumpy } from './draw-bumpy.js'
import { generate as fruits } from './draw-fruits.js'
import { generate as walls } from './draw-walls.js'
import { generate as decor } from './draw-decor.js'
import { generate as reviewSheet } from './draw-review-sheet.js'

console.log('=== Bumpy sprite pipeline ===')
floors()
bumpy()
fruits()
walls()
decor()
await reviewSheet()
console.log('=== Done. Open public/assets/sprites/_review_sheet.png to review them all at once. ===')
