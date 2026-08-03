extends Node2D
class_name Bee
## Flying enemy with simple physics: it travels in a direction and BOUNCES off
## solid tiles (platform bars), vertical walls, and the play-field edges instead
## of crossing them — so its looping trajectory always respects the level layout.
## Touching the sunflower kills it (like a spike).
##
## Two movement modes:
##  A) BOUNCE (default): flies in `dir`, reflects off solid tiles / walls / field
##     edges — trajectory always respects the layout.
##       { "start": Vector2i, "dir": Vector2, "speed": float }
##  B) PATH: follows an explicit list of cell waypoints, then ping-pongs back
##     (reverses at the ends). Use this for a hand-authored route.
##       { "path": [Vector2i, ...], "speed": float }

var world: World
var pos := Vector2.ZERO
var vel := Vector2.ZERO       # normalized direction (bounce mode)
var speed := 0.0
var anim_t := 0.0             # wing-flap timer
var col_radius := 0.0

# path mode
var path: Array = []          # PackedVector2 pixel waypoints
var path_i := 0               # index of the waypoint we're heading toward
var path_step := 1            # +1 forward, -1 reversing (ping-pong)
var move_dir := Vector2.RIGHT # last actual movement dir (for choosing the sprite)

# Directional frames:
#   f0 (wings down) / f1 (wings up) -> facing RIGHT
#   f3 (wings down) / f5 (wings up) -> facing LEFT
#   f2 / f4 -> facing FRONT (used for vertical movement)
const F_R := [preload("res://assets/sprites/bee/f0.png"), preload("res://assets/sprites/bee/f1.png")]
const F_L := [preload("res://assets/sprites/bee/f3.png"), preload("res://assets/sprites/bee/f5.png")]
const F_V := [preload("res://assets/sprites/bee/f2.png"), preload("res://assets/sprites/bee/f4.png")]

func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(C.cell_left(cell.x) + C.CELL_W / 2.0, C.cell_top(cell.y) + C.CELL_H / 2.0)

func setup(def: Dictionary, p_world: World) -> void:
	world = p_world
	col_radius = C.BUMPY_RADIUS * 1.1
	speed = def.get("speed", 3.0) * C.RES * 18.0
	if def.has("path"):
		for wp in def["path"]:
			path.append(_cell_center(wp))
		pos = path[0] if path.size() > 0 else _cell_center(Vector2i(0, 0))
		path_i = 1 if path.size() > 1 else 0
		path_step = 1
	else:
		var start: Vector2i = def.get("start", Vector2i(4, 2))
		pos = _cell_center(start)
		var d: Vector2 = def.get("dir", Vector2(1, 0))
		if d.length() < 0.01:
			d = Vector2(1, 0)
		vel = d.normalized()
	queue_redraw()

func tick(dt: float) -> void:
	anim_t += dt
	if path.size() >= 2:
		_tick_path(dt)
	else:
		_tick_bounce(dt)
	queue_redraw()

# PATH mode: fly toward path[path_i]; on arrival advance, reversing at the ends.
func _tick_path(dt: float) -> void:
	var target: Vector2 = path[path_i]
	var to := target - pos
	var dist := to.length()
	var move := speed * dt
	if dist <= move or dist < 0.001:
		pos = target
		# pick the next waypoint, ping-ponging at either end
		var nxt := path_i + path_step
		if nxt >= path.size() or nxt < 0:
			path_step = -path_step
			nxt = path_i + path_step
		path_i = clampi(nxt, 0, path.size() - 1)
	else:
		var d := to / dist
		move_dir = d
		pos += d * move

func _tick_bounce(dt: float) -> void:
	var step := vel * speed * dt
	move_dir = vel
	# Axis-separated movement + reflection: try X, then Y independently so the
	# bee slides along a surface and reflects cleanly off the axis it hits.
	var nx := pos.x + step.x
	if _blocked(nx + signf(step.x) * col_radius, pos.y):
		vel.x = -vel.x
	else:
		pos.x = nx
	var ny := pos.y + step.y
	if _blocked(pos.x, ny + signf(step.y) * col_radius):
		vel.y = -vel.y
	else:
		pos.y = ny

# True if the point lies in a solid platform bar, a vertical wall, or outside
# the playable field.
func _blocked(px: float, py: float) -> bool:
	# play-field boundary
	var top := C.cell_top(0)
	var bottom := C.cell_top(C.ROWS)
	if px < 0.0 or px > C.VIEW_W or py < top or py > bottom:
		return true
	if world == null:
		return false
	var c := int(floor(px / C.CELL_W))
	var r := int(floor((py - C.TOP_HUD) / C.CELL_H))
	if not world.in_bounds(c, r):
		return true
	# solid platform bar occupies the bottom PLAT_H strip of a floored cell
	if world.effective_floor(c, r) != null:
		var inset := C.CELL_W * C.TILE_INSET_FRAC
		var bx := C.cell_left(c) + inset
		var bw := C.CELL_W - inset * 2.0
		var by := C.cell_top(r) + C.CELL_H - C.PLAT_H
		var bbot := C.cell_top(r) + C.CELL_H
		if px >= bx and px <= bx + bw and py >= by and py <= bbot:
			return true
	# vertical walls: reflect off a solid/spike edge on either side of this cell
	if _wall_at(c, r, px):
		return true
	return false

func _wall_at(c: int, r: int, px: float) -> bool:
	# right edge of (c,r) is a wall?
	var er := world.right_edge_of(c, r)
	var wr = er.get("wall")
	if (wr == C.WALL_SOLID or wr == C.WALL_SPIKE) and px >= C.cell_left(c + 1) - C.LINE_W * 3.0:
		return true
	var el := world.left_edge_of(c, r)
	var wl = el.get("wall")
	if (wl == C.WALL_SOLID or wl == C.WALL_SPIKE) and px <= C.cell_left(c) + C.LINE_W * 3.0:
		return true
	return false

func radius() -> float:
	return col_radius

func hits(point: Vector2) -> bool:
	return pos.distance_to(point) <= col_radius + C.BUMPY_RADIUS * 0.6

func _draw() -> void:
	# Pick frame set by dominant travel axis; flap wings by alternating the pair.
	var frames: Array
	if absf(move_dir.y) > absf(move_dir.x):
		frames = F_V                       # vertical -> front-facing
	elif move_dir.x >= 0.0:
		frames = F_R                       # rightward
	else:
		frames = F_L                       # leftward
	var flap := int(anim_t * 10.0) % 2     # ~5 flaps/sec
	var tex: Texture2D = frames[flap]
	var ts: Vector2 = tex.get_size()
	var target: float = C.BUMPY_RADIUS * 2.8
	var sc: float = target / maxf(ts.x, ts.y)
	var w: float = ts.x * sc
	var h: float = ts.y * sc
	draw_texture_rect(tex, Rect2(Vector2(pos.x - w / 2.0, pos.y - h / 2.0), Vector2(w, h)), false)
