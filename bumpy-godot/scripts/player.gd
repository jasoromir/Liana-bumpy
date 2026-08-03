extends Node2D
class_name Player
## Bumpy — grid-discrete bouncing state machine.
## Faithful port of src/engine/bumpy.ts.
##
## IMPORTANT: This deliberately does NOT use CharacterBody2D / gravity /
## move_and_slide(). Per the confirmed mechanics spec, Bumpy is 100%
## grid-locked: he occupies one cell (c,r) and a "phase" describes what he is
## doing inside / transitioning out of that cell. No velocity floats.
## State = (c, r, phase, jump_shift_used, slide_dir). This keeps every level
## enumerable / BFS-solvable.
##
## Phases (mirrors the TS discriminated union):
##   bouncing  — oscillating in place on cell floor   {t}
##   hopping   — arc-hop one cell sideways             {t, from_c, to_c}
##   rising    — ascending one row                     {t, to_c}
##   falling   — descending one row                    {t, to_c}
##   stuck     — honey                                 {t}
##   dead      {t}
##   won       {t}

var world: World
var c := 0
var r := 0
var phase := {"type": "bouncing", "t": 0.0}
var facing := 1            # 1 or -1
var jump_shift_used := false  # has the once-per-jump sideways press been consumed?
var air_shift_dir := 0     # captured sideways dir for the current jump (-1,0,1)
var slide_dir := 0        # active ice slide: -1, 0, 1
var bounce_move := 0       # remaining forced side-bounce hops (SIDE/DSIDE); sign = dir

# Bouncing-sunflower sprites (poses chosen by phase in _draw).
const TEX := {
	"idle": preload("res://assets/sprites/sunflower/idle.png"),
	"apex": preload("res://assets/sprites/sunflower/apex.png"),
	"squeeze": preload("res://assets/sprites/sunflower/squeeze.png"),
	"air_left": preload("res://assets/sprites/sunflower/air_left.png"),
	"air_right": preload("res://assets/sprites/sunflower/air_right.png"),
	"hit": preload("res://assets/sprites/sunflower/hit.png"),
	"landing": preload("res://assets/sprites/sunflower/landing.png"),
}

func setup(p_world: World) -> void:
	world = p_world
	respawn()

func respawn() -> void:
	c = world.spawn_pos["c"]
	r = world.spawn_pos["r"]
	facing = 1
	jump_shift_used = false
	air_shift_dir = 0
	slide_dir = 0
	_begin_cell()

func is_dead() -> bool:
	return phase["type"] == "dead"

func has_won() -> bool:
	return phase["type"] == "won"

# --- input helpers (edge/level detection mirrors Input class) ---
func _read_dir() -> int:
	if Input.is_action_pressed("bumpy_left"):
		return -1
	if Input.is_action_pressed("bumpy_right"):
		return 1
	return 0

# --- per-frame update ---
func tick(dt: float) -> void:
	var dt_s := dt
	match phase["type"]:
		"bouncing": _tick_bouncing(dt_s)
		"hopping":  _tick_hopping(dt_s)
		"rising":   _tick_rising(dt_s)
		"air_shift": _tick_air_shift(dt_s)
		"falling":  _tick_falling(dt_s)
		"stuck":    _tick_stuck(dt_s)
		"teleporting": _tick_teleport(dt_s)
		"dead", "won": phase["t"] += dt_s
	queue_redraw()

# Collect fruit / detect win the instant Bumpy enters ANY cell (including
# cells he passes through mid-jump or mid-fall). Returns true if the turn
# ended here (won), so callers can stop.
func _enter_cell_effects() -> bool:
	if world.collect_fruit(c, r):
		Audio.play("woof")   # dog-face "coin" pickup -> cute bark
	if world.exit_open and world.exit_pos != null \
			and c == world.exit_pos["c"] and r == world.exit_pos["r"]:
		phase = {"type": "won", "t": 0.0}
		Audio.play("level_clear")
		return true
	return false

# Called whenever Bumpy comes to occupy a cell and must re-evaluate what to do
# (land & bounce, fall, die, stick, ...). Used after a hop, after a fall step,
# and whenever an air move ends without continuing upward.
func _begin_cell(arrival_dir := 0) -> void:
	if _enter_cell_effects():
		return

	# A forced side-bounce in progress keeps flinging until its count runs out
	# (carries Bumpy across intermediate cells, even hazards).
	if bounce_move != 0:
		var bd := signi(bounce_move)
		bounce_move -= bd            # consume one hop
		if world.can_cross_horizontal(c, c + bd, r):
			facing = bd
			_try_hop(bd)
			return
		bounce_move = 0             # blocked -> stop the chain here

	var cell_floor = world.effective_floor(c, r)
	if cell_floor == null:
		_begin_fall()
		return

	# Landing on upward-facing spikes (SPIKE or SPIKE_UPDOWN) is fatal.
	if cell_floor == C.SPIKE or cell_floor == C.SPIKE_UPDOWN:
		_die()
		return
	if cell_floor == C.GREEN:
		world.decay_green(c, r)
	if cell_floor == C.SHRINK:
		world.decay_shrink(c, r)   # each landing shortens it, then it vanishes
	if cell_floor == C.HONEY:
		if phase["type"] != "stuck":
			Audio.play("honey")
		phase = {"type": "stuck", "t": 0.0}
		slide_dir = 0
		return
	if cell_floor == C.BUMPER:
		if slide_dir != 0:
			slide_dir = -slide_dir
		else:
			facing = -facing

	jump_shift_used = false
	air_shift_dir = 0

	# ===== TRAMPOLINE: auto-launch upward on landing (no jump press) =====
	if cell_floor == C.TRAMPOLINE:
		slide_dir = 0
		Audio.play("trampoline")
		world.pulse_cell(c, r)   # spring compress/extend animation
		if not _try_start_rise() and not is_dead():
			phase = {"type": "bouncing", "t": 0.0}
		return

	# ===== TELEPORT: absorbed here, launched upward from the NEXT teleporter =====
	if cell_floor == C.TELEPORT:
		slide_dir = 0
		_do_teleport()
		return

	# ===== SIDE-BOUNCE ledges: landing forces a hop in the slope direction =====
	# SIDE_L/R = 1 cell; DSIDE_L/R = 2 cells (chained hops).
	if cell_floor == C.SIDE_L or cell_floor == C.SIDE_R \
			or cell_floor == C.DSIDE_L or cell_floor == C.DSIDE_R:
		slide_dir = 0
		# Slope art determines the bounce direction: a *_L tile's ramp rises on the
		# right / falls to the right, so it flings Bumpy RIGHT (and vice-versa).
		var bdir := 1 if (cell_floor == C.SIDE_L or cell_floor == C.DSIDE_L) else -1
		var count := 2 if (cell_floor == C.DSIDE_L or cell_floor == C.DSIDE_R) else 1
		Audio.play("trampoline")
		world.pulse_cell(c, r)   # bumper flex animation
		facing = bdir
		_begin_side_bounce(bdir, count)
		return

	# ===== GATE_DOWN: stand on top; press Down (any time while bouncing) to drop.
	# The actual Down-press is handled in _tick_bouncing so it works whenever the
	# player presses it, not only on the landing frame. Here we just bounce.
	if cell_floor == C.GATE_DOWN:
		slide_dir = 0
		phase = {"type": "bouncing", "t": 0.0}
		return

	# ===== ICE: glide, don't bounce =====
	# On ice you slide flat in your current direction and DON'T bounce by default.
	# The glide continues until a non-ice tile, a wall, or an Up press (jump off).
	if cell_floor == C.ICE:
		# Up press jumps off the ice (cancels the slide).
		if Input.is_action_just_pressed("bumpy_jump"):
			slide_dir = 0
			if not _try_start_rise() and not is_dead():
				phase = {"type": "bouncing", "t": 0.0}
			return
		# Establish/keep a slide direction: existing slide, else arrival momentum,
		# else a held key.
		var idir := slide_dir
		if idir == 0:
			idir = arrival_dir if arrival_dir != 0 else _read_dir()
		if idir != 0:
			slide_dir = idir
			facing = idir
			_try_hop(idir, true)   # true = flat glide (no bounce arc)
			return
		# no momentum on ice -> just bounce gently in place until a key is pressed
		phase = {"type": "bouncing", "t": 0.0}
		return

	# ===== Non-ice: a held direction continues movement IMMEDIATELY =====
	# (no dead bounce-in-place between hops -> smooth, responsive flow)
	slide_dir = 0
	var dir := _read_dir()
	if dir != 0:
		facing = dir
		_try_hop(dir)
		return

	phase = {"type": "bouncing", "t": 0.0}

# Straight-down fall. Falling is UNCONTROLLABLE (no steering, no rising) — it
# continues one cell per FALL_S until Bumpy lands on a tile.
func _begin_fall() -> void:
	_leave_cell()  # dissolving wood breaks if we fall off it
	phase = {"type": "falling", "t": 0.0, "to_c": c}

# Enter the teleporter at the current cell: begin a two-stage teleport animation
# (absorb at source -> emerge at destination -> launch upward). Used both when
# falling onto a teleporter and when pressing Down while hovering over one.
func _do_teleport() -> void:
	var dest = world.next_teleporter(c, r)
	if dest == null:
		phase = {"type": "bouncing", "t": 0.0}  # lone teleporter -> just bounce
		return
	Audio.play("trampoline")
	world.pulse_cell(c, r)                 # entry flash at the source
	# stage "in": hold at the source while Bumpy is absorbed, then relocate.
	phase = {"type": "teleporting", "t": 0.0, "stage": "in", "dest_c": dest.x, "dest_r": dest.y}

func _tick_teleport(dt: float) -> void:
	phase["t"] += dt
	if phase["stage"] == "in":
		if phase["t"] >= C.TELEPORT_IN_S:
			# relocate to the destination portal and hold there ("out" stage)
			c = phase["dest_c"]
			r = phase["dest_r"]
			world.pulse_cell(c, r)         # arrival flash at the destination
			if _enter_cell_effects():      # collect a fruit sitting on the dest portal
				return
			phase = {"type": "teleporting", "t": 0.0, "stage": "out"}
	else:  # "out": emerge pause, then launch upward
		if phase["t"] >= C.TELEPORT_OUT_S:
			# Launch up out of the destination portal. If something overhead blocks
			# the rise (spike/ceiling/another tile), just bounce on the portal — the
			# player can then press Up to retry or Down to chain onward.
			if not _try_start_rise():
				if not is_dead():
					phase = {"type": "bouncing", "t": 0.0}

func _tick_bouncing(dt: float) -> void:
	phase["t"] += dt

	# GATE_DOWN: press Down at any time while bouncing on it to drop through.
	if Input.is_action_just_pressed("bumpy_down") \
			and world.effective_floor(c, r) == C.GATE_DOWN:
		world.pulse_cell(c, r)   # gate opens as we drop through, then shuts
		Audio.play("gate")
		r += 1
		if r >= world.level["rows"]:
			_die()
		else:
			_begin_cell()
		return

	if Input.is_action_just_pressed("bumpy_jump"):
		# On a TELEPORT tile, Jump/Up re-enters the portal (chains to the next)
		# instead of trying to bounce upward off it.
		if world.effective_floor(c, r) == C.TELEPORT:
			_do_teleport()
			return
		jump_shift_used = false
		air_shift_dir = 0
		if not _try_start_rise() and not is_dead():
			# blocked overhead (ceiling / solid / brick we just bumped) -> stay bouncing
			# (if _try_start_rise killed us on overhead spikes, leave the death intact)
			phase = {"type": "bouncing", "t": 0.0}
		return

	# Responsive sideways control: act on a held direction the moment we touch
	# down, instead of waiting out the whole bounce in place. The ball is "on the
	# floor" near the start/end of the bounce cycle.
	var pt: float = phase["t"]
	var on_floor: bool = pt < dt * 1.5 or pt >= C.BOUNCE_S
	if on_floor:
		var dir := _read_dir()
		if dir != 0:
			_handle_bounce_landing(dir)
			return

	if phase["t"] >= C.BOUNCE_S:
		phase["t"] -= C.BOUNCE_S
		_handle_bounce_landing(0)

func _handle_bounce_landing(dir: int) -> void:
	var cell_floor = world.effective_floor(c, r)

	if cell_floor == C.GREEN:
		world.decay_green(c, r)
	if cell_floor == C.SHRINK:
		world.decay_shrink(c, r)   # in-place bounces shorten it too, not just landings
	if cell_floor == C.SPIKE or cell_floor == C.SPIKE_UPDOWN:
		_die()
		return
	if cell_floor == null:
		_begin_fall()
		return
	# TELEPORT: fire on every bounce landing too (not just the first _begin_cell),
	# so arriving sideways or after a blocked launch still teleports instead of
	# dead-bouncing on the portal.
	if cell_floor == C.TELEPORT:
		slide_dir = 0
		_do_teleport()
		return

	# ice slide carries: keep sliding without bouncing.
	if cell_floor == C.ICE and slide_dir != 0:
		_try_hop(slide_dir, true)
		return

	if dir != 0:
		facing = dir
		if cell_floor == C.ICE:
			slide_dir = dir
			_try_hop(dir, true)   # glide, don't bounce
		else:
			_try_hop(dir)
	else:
		if cell_floor != C.ICE:
			slide_dir = 0

func _try_hop(dir: int, flat := false) -> void:
	var to_c := c + dir
	# Moving into a spiked vertical wall is fatal.
	if _edge_is_spike(c, to_c, r):
		_die()
		return
	if not world.can_cross_horizontal(c, to_c, r):
		# Blocked by a wall / map edge. On ice this ends the slide.
		if slide_dir != 0:
			Audio.play("bump")   # skidded into a wall while sliding
		slide_dir = 0
		phase = {"type": "bouncing", "t": 0.0}
		return
	var lo: int = min(c, to_c)
	var edge := world.right_edge_of(lo, r)
	var wall = edge.get("wall")
	if wall == C.WALL_GATE:
		world.toggle_gate(c, to_c, r)
		Audio.play("gate")
	# Crossing a directional wall gate -> flash it open then closed.
	if wall == C.WALL_GATE_LR or wall == C.WALL_GATE_RL:
		world.pulse_edge(lo, r)
		Audio.play("gate")
	# flat = ice glide (slide across flat); otherwise a bounce-arc hop.
	Audio.play("ice" if flat else "hop")
	_leave_cell()  # dissolving wood breaks as we leave it
	phase = {"type": "hopping", "t": 0.0, "from_c": c, "to_c": to_c, "dir": dir, "flat": flat}

func _tick_hopping(dt: float) -> void:
	phase["t"] += dt
	var dur: float = C.GLIDE_S if phase.get("flat", false) else C.HOP_S
	if phase["t"] >= dur:
		var d: int = phase.get("dir", 0)
		c = phase["to_c"]
		_begin_cell(d)

# Forced side-bounce: fling Bumpy `count` cells in `dir`. Chains via bounce_move,
# which _begin_cell consumes on each landing. Blocked by walls / map edge (stops).
func _begin_side_bounce(dir: int, count: int) -> void:
	if count <= 0 or not world.can_cross_horizontal(c, c + dir, r):
		bounce_move = 0
		phase = {"type": "bouncing", "t": 0.0}
		return
	bounce_move = (count - 1) * dir   # remaining hops after this one
	_try_hop(dir)

# Called the instant Bumpy commits to leaving his current cell (hop/rise/fall).
# Dissolving wood breaks here: it supported one landing/bounce, now it's gone.
func _leave_cell() -> void:
	if world.cell_at(c, r).get("floor") == C.WOOD:
		world.break_wood(c, r)

# Is the edge between (from_c) and (to_c) at row r a spiked wall?
func _edge_is_spike(from_c: int, to_c: int, r: int) -> bool:
	var edge := world.right_edge_of(from_c, r) if to_c > from_c else world.left_edge_of(from_c, r)
	return edge.get("wall") == C.WALL_SPIKE

# Attempt to begin (or continue) rising one row straight up. Returns true if a
# rise started, false if blocked. ALWAYS leaves a definite state when it returns
# false to the caller's responsibility — it never leaves a stale rising phase.
func _try_start_rise() -> bool:
	# Hard ceiling: never rise above the top row.
	if r == 0:
		return false
	var above = world.effective_floor(c, r - 1)
	if above == C.SPIKE_UPDOWN or above == C.SPIKE_DOWN:
		# Down-facing spikes overhead. ALLOW the rise to start — Bumpy keeps going
		# up INTO the spikes and dies on entry (handled in _tick_rising). The rise
		# gives a reaction window: pressing Down cancels the rise and drops safely.
		pass
	elif above == C.SPIKE:
		# plain spikes point UP only -> flat underside is a solid BONK, can't enter
		return false
	elif above == C.BRICK:
		var cell := world.cell_at(c, r - 1)
		if not cell.get("floorBroken", false):
			world.hit_brick(c, r - 1)  # break it on contact; don't pass through this bounce
			Audio.play("brick")
		return false
	elif above == C.WOOD:
		var wcell := world.cell_at(c, r - 1)
		if not wcell.get("floorBroken", false):
			world.break_wood(c, r - 1)  # punch through dissolving wood from below
		return false
	elif above == C.ARROW_UP or above == C.GATE_UP:
		if above == C.GATE_UP:
			world.pulse_cell(c, r - 1)   # gate flashes open as we pass up through
			Audio.play("gate")
		pass  # one-way: can rise UP through it from below
	elif above != null:
		return false  # solid platform overhead -> blocked
	_leave_cell()  # dissolving wood breaks as we launch off it
	# Only the FIRST rise of a jump is a "launch"; auto-continued rises are silent.
	if phase["type"] != "rising":
		Audio.play("jump")
	phase = {"type": "rising", "t": 0.0}
	return true

func _tick_rising(dt: float) -> void:
	phase["t"] += dt

	# Rising is AUTOMATIC once started (no need to hold jump). It continues
	# upward until: a tile is hit, a side key is pressed, or down is pressed.

	# Capture ONE sideways press for the whole jump. Once captured, no more.
	if air_shift_dir == 0 and not jump_shift_used:
		var dir := _read_dir()
		if dir != 0:
			air_shift_dir = dir
			facing = dir
			jump_shift_used = true

	# Down cancels the rise. If we're currently OVER a teleporter (i.e. we were
	# launched up out of one and Down here), re-enter it and chain to the next
	# teleporter instead of just dropping through to the cell below.
	if Input.is_action_just_pressed("bumpy_down"):
		if world.effective_floor(c, r) == C.TELEPORT:
			_do_teleport()
		else:
			_begin_fall()
		return

	# SPIKE DODGE: if a sideways press is queued AND the cell we're about to rise
	# into is deadly (down-facing spikes), peel off sideways NOW from the current
	# row instead of rising into the spikes. This is the teleport-under-spikes
	# escape. In every other case the shift waits until the rise completes (below),
	# so the visual position matches the logical row (no snap-down glitch).
	if air_shift_dir != 0 and r > 0:
		var overhead = world.effective_floor(c, r - 1)
		if overhead == C.SPIKE_DOWN or overhead == C.SPIKE_UPDOWN:
			_begin_air_shift(air_shift_dir)
			return

	if phase["t"] >= C.JUMP_RISE_S:
		r -= 1
		if _enter_cell_effects():
			return
		# Rose INTO a down-facing spike tile -> death on contact (you didn't press
		# Down or a side key in time). "keep going up and hit the spikes" case.
		var here = world.effective_floor(c, r)
		if here == C.SPIKE_DOWN or here == C.SPIKE_UPDOWN:
			_die()
			return
		# A sideways press this jump -> now that we've risen one row, move one cell
		# over from THIS row, then settle. (Shift happens at the top of the rise so
		# the visual matches the logical row — no snap.)
		if air_shift_dir != 0:
			_begin_air_shift(air_shift_dir)
			return
		# Passed UP through a one-way gate -> settle and bounce ON it (don't fall
		# back down through it, don't keep rising).
		if here == C.GATE_UP:
			_begin_cell()
			return
		# Otherwise keep rising automatically until something stops us.
		if not _try_start_rise() and not is_dead():
			_begin_fall()  # hit ceiling / solid -> fall back down
			# (if overhead spikes killed us, leave the death intact)

# A single in-air sideways move of exactly one cell, after which Bumpy falls
# straight down. Cannot rise or steer again until he lands.
func _begin_air_shift(dir: int) -> void:
	var to_c := c + dir
	# Moving into a spiked vertical wall is fatal.
	if _edge_is_spike(c, to_c, r):
		_die()
		return
	if not world.can_cross_horizontal(c, to_c, r):
		_begin_fall()  # wall in the way -> just drop straight down
		return
	var lo: int = min(c, to_c)
	var edge := world.right_edge_of(lo, r)
	var wall = edge.get("wall")
	if wall == C.WALL_GATE:
		world.toggle_gate(c, to_c, r)
		Audio.play("gate")
	if wall == C.WALL_GATE_LR or wall == C.WALL_GATE_RL:
		world.pulse_edge(lo, r)
		Audio.play("gate")
	phase = {"type": "air_shift", "t": 0.0, "from_c": c, "to_c": to_c, "dir": dir}

func _tick_air_shift(dt: float) -> void:
	phase["t"] += dt
	if phase["t"] >= C.HOP_S:
		var d: int = phase.get("dir", 0)
		c = phase["to_c"]
		# Land if the destination cell has a floor; otherwise fall straight down
		# until a tile is hit. _begin_cell() handles both (and fruit/exit/spike).
		_begin_cell(d)

func _tick_falling(dt: float) -> void:
	# Falling is UNCONTROLLABLE — no steering, no rising. Straight down.
	phase["t"] += dt
	if phase["t"] >= C.FALL_S:
		r += 1
		if r >= world.level["rows"]:
			_die()
			return
		_begin_cell()  # collects fruit en route; lands & bounces if a floor is here

func _tick_stuck(dt: float) -> void:
	phase["t"] += dt
	var dir := _read_dir()
	if dir != 0:
		_try_hop(dir)

func _die() -> void:
	phase = {"type": "dead", "t": 0.0}
	Audio.play("death")

# Public: kill from an external hazard (e.g. touched by a bee). No-op if already
# dead or already won, so a bee can't override a win.
func kill() -> void:
	if phase["type"] != "dead" and phase["type"] != "won":
		_die()

# --- visual position ---
# All resting positions put the ball CENTER on top of the platform (rest_center_y).
# Sideways traversal (ground hop & in-air shift) routes the ball through the
# vertical MIDDLE of the cell so it reads as moving through open air rather than
# skimming/clipping the platform surface.
func visual_pos() -> Dictionary:
	var x := C.cell_center_x(c)
	var y := C.rest_center_y(r)
	var squash := 1.0
	var scale_mul := 1.0   # overall sprite scale (teleport shrink/grow)
	var t := 0.0

	match phase["type"]:
		"bouncing":
			t = phase["t"] / C.BOUNCE_S
			var h := sin(t * PI)
			y -= h * C.BOUNCE_HEIGHT
			squash = 1.0 - 0.15 * (1.0 - h)
		"hopping":
			var flat: bool = phase.get("flat", false)
			var dur: float = C.GLIDE_S if flat else C.HOP_S
			t = phase["t"] / dur
			x = lerp(C.cell_center_x(phase["from_c"]), C.cell_center_x(phase["to_c"]), t)
			var rest_y := C.rest_center_y(r)
			if flat:
				# ice glide: stay flat on the surface, no bounce arc
				y = rest_y
				squash = 1.1  # slightly flattened, "skating" look
			else:
				# parabola peaking at the midpoint: 4t(1-t) is 0 at ends, 1 at t=0.5
				y = rest_y - C.HOP_APEX * (4.0 * t * (1.0 - t))
		"rising":
			# straight up, one row — no horizontal motion during the rise
			t = phase["t"] / C.JUMP_RISE_S
			y = lerp(C.rest_center_y(r), C.rest_center_y(r - 1), t)
		"air_shift":
			# Parabolic up-and-over: rise as we leave the old cell, crest, then
			# curve down into the destination — a smooth arc, not a flat slide.
			t = phase["t"] / C.HOP_S
			x = lerp(C.cell_center_x(phase["from_c"]), C.cell_center_x(phase["to_c"]), t)
			var ay := C.rest_center_y(r)
			y = ay - C.HOP_APEX * (4.0 * t * (1.0 - t))
		"falling":
			# straight down, one row — uncontrollable. Ease IN like a quarter-circle
			# (slow start, accelerating) using 1 - cos(t * PI/2).
			t = phase["t"] / C.FALL_S
			var fe := 1.0 - cos(t * PI / 2.0)
			y = lerp(C.rest_center_y(r), C.rest_center_y(r + 1), fe)
		"dead":
			t = min(1.0, phase["t"] / 0.7)
			y -= sin(t * PI) * C.CELL_H * 0.7
			x += (t - 0.5) * 8.0
			squash = 1.0 - 0.4 * t
		"won":
			t = min(1.0, phase["t"] / 0.6)
			squash = 1.0 - t
		"stuck":
			var wob := sin((phase["t"] / 0.2) * PI * 2.0)
			x += wob * 1.0
		"teleporting":
			# shrink into the portal ("in"), pop out and grow ("out"). x/y are the
			# current cell center (already relocated for the "out" stage).
			if phase["stage"] == "in":
				t = clampf(phase["t"] / C.TELEPORT_IN_S, 0.0, 1.0)
				scale_mul = 1.0 - t          # shrink to nothing
			else:
				t = clampf(phase["t"] / C.TELEPORT_OUT_S, 0.0, 1.0)
				scale_mul = t                # grow back from nothing
			# center on the cell (no bounce offset)
			y = C.rest_center_y(r)

	return {"x": x, "y": y, "squash": squash, "scale": scale_mul}

func face_mood() -> String:
	match phase["type"]:
		"dead": return "dead"
		"falling": return "shock"
		"stuck": return "worried"
	return "happy"

# --- sprite drawing: bouncing sunflower ---
# Picks a pose texture by phase, sized so its width ~= the ball diameter, and
# applies squash/stretch by scaling. The sprite is anchored so its BOTTOM sits
# at the ball's center-bottom (sunflowers visually rest on their base).
func _draw() -> void:
	var vp := visual_pos()
	position = Vector2.ZERO  # draw in absolute view coords
	var center := Vector2(vp["x"], vp["y"])
	var squash: float = vp["squash"]

	var scale_mul: float = vp.get("scale", 1.0)   # teleport shrink/grow
	if scale_mul <= 0.01:
		return  # fully absorbed into the portal — draw nothing this frame

	var tex: Texture2D = _pose_texture()
	var ts: Vector2 = tex.get_size()
	# Target on-screen width = ball diameter; keep the sprite's aspect ratio.
	var target_w: float = C.BUMPY_RADIUS * 2.0
	var base_scale: float = target_w / ts.x
	# squash<1 -> wider & shorter; >1 (ice glide) -> taller & thinner
	var sx := base_scale * (1.0 + (1.0 - squash) * 0.8) * scale_mul
	var sy := base_scale * squash * scale_mul
	var draw_w := ts.x * sx
	var draw_h := ts.y * sy

	# anchor: horizontally centered, bottom of sprite at center.y + radius
	var pos := Vector2(center.x - draw_w / 2.0, center.y + C.BUMPY_RADIUS - draw_h)
	draw_texture_rect(tex, Rect2(pos, Vector2(draw_w, draw_h)), false)

func _pose_texture() -> Texture2D:
	match phase["type"]:
		"dead":
			return TEX["hit"]
		"rising":
			return TEX["air_left"] if facing < 0 else TEX["air_right"]
		"air_shift":
			return TEX["air_left"] if facing < 0 else TEX["air_right"]
		"falling":
			return TEX["air_left"] if facing < 0 else TEX["air_right"]
		"hopping":
			return TEX["air_left"] if facing < 0 else TEX["air_right"]
		"bouncing":
			# near the apex of the bounce show the "apex" pose, else idle
			var t: float = phase["t"] / C.BOUNCE_S
			return TEX["apex"] if (t > 0.35 and t < 0.65) else TEX["idle"]
		"stuck":
			return TEX["idle"]
		"won":
			return TEX["idle"]
	return TEX["idle"]
