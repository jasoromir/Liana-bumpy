extends Node2D
class_name WorldView
## Draws the level grid: floors, walls/gates, fruits, exit portal.
## Procedural placeholder art (swap for TileMapLayer + your PNG sprites later).
## Mirrors the tile semantics from src/engine/renderer.ts.

var world: World

# Dog-face collectibles. Each fruit "kind" maps to a breed sprite.
const DOG_TEX := {
	"strawberry": preload("res://assets/sprites/dogs/golden.png"),
	"cake": preload("res://assets/sprites/dogs/beagle.png"),
	"icecream": preload("res://assets/sprites/dogs/pug.png"),
	"lollipop": preload("res://assets/sprites/dogs/frenchie.png"),
	"drum": preload("res://assets/sprites/dogs/shepherd.png"),
	"lantern": preload("res://assets/sprites/dogs/chihuahua.png"),
	"cherry": preload("res://assets/sprites/dogs/cavalier.png"),
}

# Environment sprites for horizontal-platform floor types. Each is drawn scaled
# to the cell's platform width and BOTTOM-aligned to the cell floor (so the
# spike bar's spikes rise above the surface naturally).
const FLOOR_TEX := {
	C.RED: preload("res://assets/sprites/env/red_bar.png"),
	C.SPIKE: preload("res://assets/sprites/env/spikes_up.png"),
	C.ICE: preload("res://assets/sprites/env/ice_bar.png"),
	C.BRICK: preload("res://assets/sprites/env/brick.png"),
	C.GREEN: preload("res://assets/sprites/env/crumbling.png"),
}

# Extra tile sprites drawn with explicit vertical anchoring / flipping.
const T_SPIKE_DOWN := preload("res://assets/sprites/env/spikes_down.png")
const T_SPIKE_UPDOWN := preload("res://assets/sprites/env/spikes_updown.png")
const T_SLIDE_L := preload("res://assets/sprites/env/slide_l.png")
const T_SLIDE_R := preload("res://assets/sprites/env/slide_r.png")
const T_BUMPER := preload("res://assets/sprites/env/bumper_relaxed.png")
const T_BUMPER_EXT := preload("res://assets/sprites/env/bumper_extended.png")
const T_SPRING := preload("res://assets/sprites/env/spring_normal.png")
const T_SPRING_EXT := preload("res://assets/sprites/env/spring_extended.png")
const T_GATE_UP := preload("res://assets/sprites/env/gate_down_up.png")   # arrow points up
const T_GATE_DOWN := preload("res://assets/sprites/env/gate_up_down.png") # arrow points down
const T_GATE_H_OPEN := preload("res://assets/sprites/env/gate_h_open.png") # horizontal gate, open
const T_GATE_V_OPEN := preload("res://assets/sprites/env/gate_v_open.png") # vertical gate, open
const T_SHRINK := [
	preload("res://assets/sprites/env/shrink_3.png"),  # dur 1 (shortest)
	preload("res://assets/sprites/env/shrink_2.png"),  # dur 2
	preload("res://assets/sprites/env/shrink_1.png"),  # dur 3 (longest)
]
# Vertical wall sprites (drawn in _draw_edges).
const T_GATE_LR := preload("res://assets/sprites/env/gate_lr.png")
const T_GATE_RL := preload("res://assets/sprites/env/gate_rl.png")
const T_WALL_SPIKE := preload("res://assets/sprites/env/spikes_vertical.png")

# Exit/end-point logo (replaces the old circle portal). Rotates in 90° steps.
const T_EXIT_LOGO := preload("res://assets/sprites/env/exit_logo.png")
const EXIT_SPIN_SPEED := 1.6   # radians/sec — smooth continuous spin (~0.26 rev/s)

# Teleport tile: 5-frame spinning-galaxy animation.
const T_TELEPORT := [
	preload("res://assets/sprites/env/teleport_0.png"),
	preload("res://assets/sprites/env/teleport_1.png"),
	preload("res://assets/sprites/env/teleport_2.png"),
	preload("res://assets/sprites/env/teleport_3.png"),
	preload("res://assets/sprites/env/teleport_4.png"),
]
const TELEPORT_FPS := 10.0   # frames per second for the galaxy cycle

# Per-level background photos (cropped to the 4:3 play-grid aspect). Indexed by
# level id (1-based). Fill the play grid exactly, drawn behind tiles.
const BG_TEX := {
	1: preload("res://assets/backgrounds/lvl1.png"),
	2: preload("res://assets/backgrounds/lvl2.png"),
	3: preload("res://assets/backgrounds/lvl3.png"),
	4: preload("res://assets/backgrounds/lvl4.png"),
	5: preload("res://assets/backgrounds/lvl5.png"),
	6: preload("res://assets/backgrounds/lvl6.png"),
	7: preload("res://assets/backgrounds/lvl7.png"),
	8: preload("res://assets/backgrounds/lvl_japan.png"),  # GATE MAZE
}
var bg_tex: Texture2D = null

func setup(p_world: World) -> void:
	world = p_world
	bg_tex = BG_TEX.get(world.level.get("id", 0), null)
	queue_redraw()

var _anim_t := 0.0   # monotonic clock for tile animations (exit logo spin)

func _process(dt: float) -> void:
	# Floors decay / break and the exit opens during play, so redraw each frame.
	_anim_t += dt
	queue_redraw()

func _draw() -> void:
	if world == null:
		return
	_draw_background()
	for r in range(world.level["rows"]):
		for c in range(world.level["cols"]):
			_draw_cell(c, r)
	_draw_edges()

func _draw_background() -> void:
	var pal: Dictionary = C.PALETTE
	draw_rect(Rect2(0, 0, C.VIEW_W, C.VIEW_H), pal["bg"])

	var play_top := C.cell_top(0)
	var play_bottom := C.cell_top(C.ROWS)
	var play_h := play_bottom - play_top

	if bg_tex != null:
		# Photo fills the play grid exactly (already cropped to 4:3). A slight dark
		# overlay keeps tiles/sprites readable over busy photos.
		draw_texture_rect(bg_tex, Rect2(Vector2(0, play_top), Vector2(C.VIEW_W, play_h)), false)
		draw_rect(Rect2(0, play_top, C.VIEW_W, play_h), Color(0.04, 0.04, 0.18, 0.28))
	else:
		# fallback: cabaret stripe band (no photo for this level)
		for i in range(C.COLS * 2):
			var col: Color = pal["bg_stripe_a"] if i % 2 == 0 else pal["bg_stripe_b"]
			draw_rect(Rect2(i * (C.VIEW_W / float(C.COLS * 2)), C.TOP_HUD, C.VIEW_W / float(C.COLS * 2), 6), col)

	# faint 8x6 cell grid (dimmer over a photo so it doesn't distract)
	var grid_col: Color = pal["star"]
	grid_col.a = 0.12 if bg_tex != null else 0.25
	for c in range(C.COLS + 1):
		var gx := C.cell_left(c)
		draw_line(Vector2(gx, play_top), Vector2(gx, play_bottom), grid_col, C.LINE_W)
	for r in range(C.ROWS + 1):
		var gy := C.cell_top(r)
		draw_line(Vector2(0, gy), Vector2(C.VIEW_W, gy), grid_col, C.LINE_W)

	# hard ceiling line at the very top of the play field
	draw_line(Vector2(0, play_top), Vector2(C.VIEW_W, play_top), pal["text_dim"], C.LINE_W * 2.0)

func _draw_cell(c: int, r: int) -> void:
	var f = world.effective_floor(c, r)
	var pal: Dictionary = C.PALETTE
	# Platform spans 90% of the cell width (5% gap each side).
	var inset := C.CELL_W * C.TILE_INSET_FRAC
	var x := C.cell_left(c) + inset
	var w := float(C.CELL_W) - inset * 2.0
	var top := C.cell_top(r) + C.CELL_H - C.PLAT_H  # platform sits at bottom of cell

	# draw floor platform
	if f != null:
		match f:
			C.RED: _floor_sprite(C.RED, x, top, w)
			C.ICE: _floor_sprite(C.ICE, x, top, w)
			C.BRICK: _floor_sprite(C.BRICK, x, top, w)
			C.SPIKE: _floor_sprite(C.SPIKE, x, top, w)         # red bar w/ up-spikes art
			C.SPIKE_DOWN: _tex_bottom(T_SPIKE_DOWN, x, top, w)  # spikes hang below; safe on top
			C.SPIKE_UPDOWN: _tex_bottom(T_SPIKE_UPDOWN, x, top, w) # both sides deadly
			C.GREEN: _green_sprite(c, r, x, top, w)
			C.BUMPER: _bumper(x, top, w, pal)
			# spring: extends when bounced (pulse), springs back to rest.
			C.TRAMPOLINE: _tex_pulse(T_SPRING, T_SPRING_EXT, world.cell_pulse(c, r), x, top, w)
			C.WOOD: _wood(x, top, w, pal)
			C.HONEY: _platform(x, top, w, pal["honey"], pal["honey_top"], pal["honey_under"])
			C.CLOUD: _platform(x, top, w, pal["cloud"], pal["cloud_top"], pal["cloud_under"])
			C.SHRINK: _shrink_sprite(c, r, x, top, w, pal)
			# single-bounce "slide" ledges (tokens < >)
			C.SIDE_L: _tex_bottom(T_SLIDE_L, x, top, w)
			C.SIDE_R: _tex_bottom(T_SLIDE_R, x, top, w)
			# double-bounce "bumper" tiles (tokens { }); flex when bounced; flip R
			C.DSIDE_L: _tex_pulse(T_BUMPER, T_BUMPER_EXT, world.cell_pulse(c, r), x, top, w)
			C.DSIDE_R: _tex_pulse(T_BUMPER, T_BUMPER_EXT, world.cell_pulse(c, r), x, top, w, true)
			# floor gates: flash the open sprite while a pass-through pulse is active
			C.GATE_UP: _tex_pulse(T_GATE_UP, T_GATE_H_OPEN, world.cell_pulse(c, r), x, top, w)
			C.GATE_DOWN: _tex_pulse(T_GATE_DOWN, T_GATE_H_OPEN, world.cell_pulse(c, r), x, top, w)
			C.TELEPORT: _teleport(x, top, w, pal, world.cell_pulse(c, r))
			C.ARROW_UP, C.ARROW_DOWN, C.ARROW_LEFT, C.ARROW_RIGHT:
				_arrow(f, x, top, w, pal)

	# draw content (fruit / exit) centered in cell
	var cell := world.cell_at(c, r)
	var content = cell.get("content")
	var cx := x + w / 2.0
	var cy := C.cell_top(r) + C.CELL_H / 2.0
	if content != null:
		match content.get("kind"):
			"fruit": _fruit(content.get("fruit", "strawberry"), cx, cy, pal)
			"exit":
				if world.exit_open:
					_exit_portal(cx, cy, pal)

# Draw an environment platform sprite for floor type `f`, scaled to width `w`
# and BOTTOM-aligned so its base sits on the cell-floor line (top + PLAT_H).
# Sprites taller than PLAT_H (e.g. the spiked bar) naturally overhang upward.
func _floor_sprite(f: String, x: float, top: float, w: float) -> void:
	_tex_bottom(FLOOR_TEX[f], x, top, w)

# Draw any tile texture scaled to width `w`, BOTTOM-aligned to the cell-floor
# line (top + PLAT_H) so taller art (spikes, gates, springs) overhangs upward.
# `flip_h` mirrors horizontally (used for the right-facing bumper variant).
func _tex_bottom(tex: Texture2D, x: float, top: float, w: float, flip_h := false) -> void:
	var ts: Vector2 = tex.get_size()
	var sc: float = w / ts.x
	var dw: float = w
	var dh: float = ts.y * sc
	var base: float = top + C.PLAT_H        # cell-floor line
	var rect := Rect2(Vector2(x, base - dh), Vector2(dw, dh))
	if flip_h:
		# Mirror horizontally about the tile's center using a draw transform, so
		# the flipped sprite stays inside the SAME cell (a negative-size Rect2
		# shifts the draw into the neighbouring cell in Godot 4).
		var cx := x + dw / 2.0
		draw_set_transform(Vector2(cx, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, Rect2(Vector2(-dw / 2.0, base - dh), Vector2(dw, dh)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)  # reset
	else:
		draw_texture_rect(tex, rect, false)

# Bottom-aligned tile that switches to its "active" frame while a pulse is high
# (out-and-back, like the bounce): active frame shown when pulse>0.5, else rest.
# This gives a quick 2-frame open→close / extend→relax animation on trigger.
func _tex_pulse(rest: Texture2D, active: Texture2D, pulse: float, x: float, top: float, w: float, flip_h := false) -> void:
	var tex := active if pulse > 0.5 else rest
	_tex_bottom(tex, x, top, w, flip_h)

# Draw a vertical wall/gate sprite centered on edge x `ex`, filling the cell
# height (`ey` = cell top). Scales to CELL_H keeping the source aspect ratio.
func _tex_edge(tex: Texture2D, ex: float, ey: float) -> void:
	var ts: Vector2 = tex.get_size()
	var dh: float = float(C.CELL_H)
	var sc: float = dh / ts.y
	var dw: float = ts.x * sc
	draw_texture_rect(tex, Rect2(Vector2(ex - dw / 2.0, ey), Vector2(dw, dh)), false)

# Green/crumbling sprite that shrinks in width as its durability decays.
func _green_sprite(c: int, r: int, x: float, top: float, w: float) -> void:
	var cell := world.cell_at(c, r)
	var dur: int = cell.get("floorDurability", C.GREEN_DURABILITY)
	var frac: float = clampf(float(dur) / float(C.GREEN_DURABILITY), 0.2, 1.0)
	var gw: float = w * frac
	var gx: float = x + (w - gw) / 2.0
	_floor_sprite(C.GREEN, gx, top, gw)

# Shortening tile: width reflects remaining durability (normal/mid/short).
func _shrink_sprite(c: int, r: int, x: float, top: float, w: float, pal: Dictionary) -> void:
	var cell := world.cell_at(c, r)
	var dur: int = cell.get("floorDurability", C.SHRINK_DURABILITY)
	# pick the sprite for the remaining durability (1..3), centered in the cell.
	var idx: int = clampi(dur - 1, 0, T_SHRINK.size() - 1)
	var tex: Texture2D = T_SHRINK[idx]
	# each shrink sprite already has its own width; scale to keep source aspect
	# but cap at the cell platform width, centered.
	var native_frac: float = clampf(float(tex.get_width()) / float(T_SHRINK[T_SHRINK.size() - 1].get_width()), 0.33, 1.0)
	var gw: float = w * native_frac
	var gx: float = x + (w - gw) / 2.0
	_tex_bottom(tex, gx, top, gw)

# Side-bounce ledge: a wedge whose slope points in the bounce direction.
# dir=-1 bounces LEFT (slope high on right), dir=1 bounces RIGHT (slope high left).
func _side_bounce(x: float, top: float, w: float, pal: Dictionary, dir: int, dbl: bool) -> void:
	var h := C.PLAT_H
	var rise := h * (2.6 if dbl else 1.8)
	var bot := top + h
	var pts: PackedVector2Array
	if dir == 1:   # bounce RIGHT: wedge rises toward the right
		pts = PackedVector2Array([Vector2(x, bot), Vector2(x + w, top - rise + h), Vector2(x + w, bot)])
	else:          # bounce LEFT: wedge rises toward the left
		pts = PackedVector2Array([Vector2(x, top - rise + h), Vector2(x + w, bot), Vector2(x, bot)])
	var body: Color = pal["bumper"] if dbl else pal["arrow"]
	draw_colored_polygon(pts, body)
	# highlight the sloped edge
	var col: Color = pal["bumper_top"] if dbl else pal["arrow_top"]
	if dir == 1:
		draw_line(Vector2(x, top + h), Vector2(x + w, top - rise + h), col, C.LINE_W * 1.5)
	else:
		draw_line(Vector2(x, top - rise + h), Vector2(x + w, top + h), col, C.LINE_W * 1.5)

# Directional floor gate: green posts + a chevron pointing the pass direction.
# vdir=-1 -> pass UP (from below); vdir=1 -> pass DOWN (press Down on top).
func _floor_gate(x: float, top: float, w: float, pal: Dictionary, vdir: int) -> void:
	_platform(x, top, w, pal["tramp"], pal["tramp_top"], pal["tramp_under"])
	var cx := x + w / 2.0
	var s := C.PLAT_H * 0.6
	var cy := top + C.PLAT_H / 2.0
	# chevron pointing up (vdir<0) or down (vdir>0)
	var tip := Vector2(cx, cy - s * vdir)
	var l := Vector2(cx - s, cy + s * vdir)
	var rr := Vector2(cx + s, cy + s * vdir)
	draw_colored_polygon(PackedVector2Array([tip, l, rr]), pal["arrow_glyph"])

func _platform(x: float, top: float, w: float, body: Color, top_c: Color, under: Color) -> void:
	var h := C.PLAT_H
	var edge := C.LINE_W * 2.0
	draw_rect(Rect2(x, top, w, h), body)
	draw_rect(Rect2(x, top, w, edge), top_c)             # top highlight
	draw_rect(Rect2(x, top + h - edge, w, edge), under)  # bottom shadow

func _bumper(x: float, top: float, w: float, pal: Dictionary) -> void:
	# triangular bumpers
	_platform(x, top, w, pal["bumper"], pal["bumper_top"], pal["bumper_under"])
	var bh := C.PLAT_H
	var tri := PackedVector2Array([
		Vector2(x + w * 0.5, top - bh),
		Vector2(x + w * 0.5 - bh * 0.8, top),
		Vector2(x + w * 0.5 + bh * 0.8, top),
	])
	draw_colored_polygon(tri, pal["bumper_top"])

# up/down control which spike sets are drawn:
#   up=true,down=false  -> SPIKE (points up)
#   up=false,down=true  -> SPIKE_DOWN (hangs below; safe to stand on top)
#   up=true,down=true   -> SPIKE_UPDOWN
func _spikes(x: float, top: float, w: float, pal: Dictionary, down := false, up := true) -> void:
	var n := 5
	var sw := w / n
	var h := C.PLAT_H
	# central base bar
	draw_rect(Rect2(x, top, w, h), pal["spike_under"])
	# for a down-only tile, mark the top as a safe standable surface
	if not up:
		draw_rect(Rect2(x, top, w, C.LINE_W * 2.0), pal["red_top"])
	for i in range(n):
		var sx := x + i * sw
		if up:
			var up_tri := PackedVector2Array([
				Vector2(sx, top + h * 0.4),
				Vector2(sx + sw / 2.0, top - h * 0.7),
				Vector2(sx + sw, top + h * 0.4),
			])
			draw_colored_polygon(up_tri, pal["spike"])
			draw_line(Vector2(sx + sw / 2.0, top - h * 0.7), Vector2(sx + sw / 2.0, top + h * 0.3), pal["spike_top"], C.LINE_W)
		if down:
			var dn_tri := PackedVector2Array([
				Vector2(sx, top + h * 0.6),
				Vector2(sx + sw / 2.0, top + h * 1.7),
				Vector2(sx + sw, top + h * 0.6),
			])
			draw_colored_polygon(dn_tri, pal["spike"])

func _green(c: int, r: int, x: float, top: float, w: float, pal: Dictionary) -> void:
	var cell := world.cell_at(c, r)
	var dur: int = cell.get("floorDurability", C.GREEN_DURABILITY)
	# width shrinks as durability decays
	var frac := clampf(float(dur) / float(C.GREEN_DURABILITY), 0.0, 1.0)
	var gw := w * frac
	var gx := x + (w - gw) / 2.0
	_platform(gx, top, gw, pal["green"], pal["green_top"], pal["green_under"])

func _brick(x: float, top: float, w: float, pal: Dictionary) -> void:
	var h := C.PLAT_H
	var lw := C.LINE_W
	draw_rect(Rect2(x, top, w, h), pal["brick"])
	draw_rect(Rect2(x, top, w, lw * 2.0), pal["brick_top"])
	# mortar lines (grid of 4)
	draw_line(Vector2(x + w / 4.0, top), Vector2(x + w / 4.0, top + h), pal["brick_mortar"], lw)
	draw_line(Vector2(x + w / 2.0, top), Vector2(x + w / 2.0, top + h), pal["brick_mortar"], lw)
	draw_line(Vector2(x + 3.0 * w / 4.0, top), Vector2(x + 3.0 * w / 4.0, top + h), pal["brick_mortar"], lw)
	draw_line(Vector2(x, top + h / 2.0), Vector2(x + w, top + h / 2.0), pal["brick_mortar"], lw)

func _trampoline(x: float, top: float, w: float, pal: Dictionary) -> void:
	# green pad with a zig-zag "spring" coil drawn above it
	_platform(x, top, w, pal["tramp"], pal["tramp_top"], pal["tramp_under"])
	var lw := C.LINE_W
	var coils := 5
	var amp := C.PLAT_H * 0.55
	var pts := PackedVector2Array()
	for i in range(coils * 2 + 1):
		var fx := x + w * float(i) / float(coils * 2)
		var fy := top - (amp if i % 2 == 1 else 0.0)
		pts.append(Vector2(fx, fy))
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], pal["tramp_spring"], lw)

func _wood(x: float, top: float, w: float, pal: Dictionary) -> void:
	# planks with horizontal grain lines (reads as breakable wood)
	_platform(x, top, w, pal["wood"], pal["wood_top"], pal["wood_under"])
	var h := C.PLAT_H
	var lw := C.LINE_W
	draw_line(Vector2(x, top + h * 0.4), Vector2(x + w, top + h * 0.4), pal["wood_grain"], lw)
	draw_line(Vector2(x, top + h * 0.7), Vector2(x + w, top + h * 0.7), pal["wood_grain"], lw)
	# plank seams
	draw_line(Vector2(x + w / 3.0, top), Vector2(x + w / 3.0, top + h), pal["wood_grain"], lw)
	draw_line(Vector2(x + 2.0 * w / 3.0, top), Vector2(x + 2.0 * w / 3.0, top + h), pal["wood_grain"], lw)

func _arrow(f: String, x: float, top: float, w: float, pal: Dictionary) -> void:
	_platform(x, top, w, pal["arrow"], pal["arrow_top"], pal["arrow"])
	var cx := x + w / 2.0
	var cy := top + C.PLAT_H / 2.0
	var g: Color = pal["arrow_glyph"]
	match f:
		C.ARROW_UP: _glyph_tri(cx, cy, 0, g)
		C.ARROW_DOWN: _glyph_tri(cx, cy, PI, g)
		C.ARROW_LEFT: _glyph_tri(cx, cy, -PI / 2.0, g)
		C.ARROW_RIGHT: _glyph_tri(cx, cy, PI / 2.0, g)

func _glyph_tri(cx: float, cy: float, rot: float, col: Color) -> void:
	var s := C.PLAT_H * 0.4
	var pts := PackedVector2Array([
		Vector2(0, -s), Vector2(-s, s * 0.75), Vector2(s, s * 0.75),
	])
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(cx, cy) + p.rotated(rot))
	draw_colored_polygon(out, col)

func _fruit(kind: String, cx: float, cy: float, pal: Dictionary) -> void:
	var tex: Texture2D = DOG_TEX.get(kind, DOG_TEX["strawberry"])
	var ts: Vector2 = tex.get_size()
	# Size so the dog face ~= the ball/fruit footprint (diameter), keep aspect.
	var target: float = C.FRUIT_RADIUS * 2.2
	var sc: float = target / maxf(ts.x, ts.y)
	var w: float = ts.x * sc
	var h: float = ts.y * sc
	# Fake fruit looks IDENTICAL to a real dog (indistinguishable decoy).
	draw_texture_rect(tex, Rect2(Vector2(cx - w / 2.0, cy - h / 2.0), Vector2(w, h)), false)

func _exit_portal(cx: float, cy: float, _pal: Dictionary) -> void:
	# End-point logo, drawn centered and spinning smoothly about its center.
	# The sprite is a perfect square, so continuous rotation never clips.
	var ts: Vector2 = T_EXIT_LOGO.get_size()
	var target: float = C.FRUIT_RADIUS * 2.4
	var sc: float = target / maxf(ts.x, ts.y)
	var size := ts * sc
	var angle := _anim_t * EXIT_SPIN_SPEED   # radians/sec -> smooth spin
	draw_set_transform(Vector2(cx, cy), angle, Vector2.ONE)
	draw_texture_rect(T_EXIT_LOGO, Rect2(-size / 2.0, size), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)  # reset

# Teleport tile: a glowing purple portal ring sitting on a small base bar.
# `pulse` (0..1) flashes it brighter when Bumpy enters/exits.
func _teleport(x: float, top: float, w: float, _pal: Dictionary, pulse: float) -> void:
	# Spinning-galaxy portal: cycle through the 5 frames. Sits centered on the
	# cell floor; a pass-through pulse briefly brightens and enlarges it.
	var frame: int = int(_anim_t * TELEPORT_FPS) % T_TELEPORT.size()
	var tex: Texture2D = T_TELEPORT[frame]
	var ts: Vector2 = tex.get_size()
	# scale so the galaxy spans a bit wider than the cell platform, keep aspect
	var draw_w: float = w * 1.15 * (1.0 + 0.15 * pulse)
	var sc: float = draw_w / ts.x
	var size := ts * sc
	# center on the cell floor line (portal hovers on the tile)
	var cx := x + w / 2.0
	var cy := top + C.PLAT_H / 2.0
	var modulate := Color(1, 1, 1, 1.0)
	if pulse > 0.0:
		modulate = Color(1.4, 1.4, 1.5, 1.0)   # flash brighter on teleport
	draw_texture_rect(tex, Rect2(Vector2(cx - size.x / 2.0, cy - size.y / 2.0), size), false, modulate)

func _draw_edges() -> void:
	var pal: Dictionary = C.PALETTE
	for r in range(world.level["rows"]):
		for c in range(world.level["cols"] - 1):
			var e := world.right_edge_of(c, r)
			var wall = e.get("wall")
			if wall == null:
				continue
			var ex := C.cell_left(c + 1)
			var ey := C.cell_top(r)
			var hw := C.LINE_W * 3.0  # half-width of a wall bar
			if wall == C.WALL_SOLID:
				draw_rect(Rect2(ex - hw, ey, hw * 2, C.CELL_H), pal["wall"])
				draw_rect(Rect2(ex - hw, ey, hw * 2, C.LINE_W * 3.0), pal["wall_top"])
			elif wall == C.WALL_GATE:
				var col: Color = pal["gate_open"] if e.get("gateOpen", false) else pal["gate_closed"]
				draw_rect(Rect2(ex - hw, ey, hw * 2, C.CELL_H), col)
			elif wall == C.WALL_SPIKE:
				# central bar with spikes pointing out to BOTH sides (vertical sprite)
				_tex_edge(T_WALL_SPIKE, ex, ey)
			elif wall == C.WALL_GATE_LR or wall == C.WALL_GATE_RL:
				# directional vertical gate: flash the OPEN sprite while a
				# pass-through pulse is active, else the closed directional art.
				if world.edge_pulse(c, r) > 0.5:
					_tex_edge(T_GATE_V_OPEN, ex, ey)
				else:
					_tex_edge(T_GATE_LR if wall == C.WALL_GATE_LR else T_GATE_RL, ex, ey)
