extends Node
## Headless logic test. Run as a scene so the autoload `C` is registered:
##   godot --headless res://scenes/SimTest.tscn
## Drives World + Player directly (no input device) and asserts core mechanics,
## then BFS-proves the test map is fully solvable under the real movement rules.

func _ready() -> void:
	var failures := 0

	# ===== TEST MAP (open scatter map) =====
	var world := World.new(Levels.test_arena())
	failures += _check("spawn at (0,5)", world.spawn_pos["c"] == 0 and world.spawn_pos["r"] == 5)
	failures += _check("fruits counted (6)", world.fruits_remaining == 6)
	failures += _check("exit closed at start", world.exit_open == false)
	failures += _check("open ceiling: row 0 all empty", _row_empty(world, 0))
	failures += _check("spawn column not blocked above", world.effective_floor(0, 4) == null)

	# player begins bouncing on spawn floor
	var p := Player.new()
	p.setup(world)
	failures += _check("starts on spawn cell", p.c == 0 and p.r == 5)
	failures += _check("starts bouncing", p.phase["type"] == "bouncing")

	# bounce in place: after one full BOUNCE_S with no input, stays put
	_advance(p, C.BOUNCE_S + 0.01)
	failures += _check("still on (0,5) after a bounce with no input", p.c == 0 and p.r == 5)

	# ===== MOVEMENT / JUMP MODEL =====
	# HARD CEILING: rising can never go above row 0
	var p4 := Player.new()
	p4.setup(World.new(Levels.test_arena()))
	p4.c = 0; p4.r = 0
	p4.phase = {"type": "bouncing", "t": 0.0}
	failures += _check("at top row, _try_start_rise blocked", p4._try_start_rise() == false)

	# SPIKE (up-only) OVERHEAD: hitting the flat underside is a solid BONK, not death.
	var ws := World.new(_mechanics_level())
	var pspk := Player.new()
	pspk.setup(ws)
	ws.set_cell(3, 2, Levels.tile(C.SPIKE))
	pspk.c = 3; pspk.r = 3
	pspk.phase = {"type": "bouncing", "t": 0.0}
	var blocked: bool = pspk._try_start_rise()  # returns false (blocked), no death
	failures += _check("up-spike overhead bonks (no rise, no death)", blocked == false and pspk.phase["type"] == "bouncing")

	# SPIKE_DOWN overhead: rising into a down-spike CEILING STARTS the rise (you go
	# up into the spikes) and DIES on entry — the rise itself is the reaction window.
	var wsd := World.new(_mechanics_level())
	var psd := Player.new()
	psd.setup(wsd)
	wsd.set_cell(3, 2, Levels.tile(C.SPIKE_DOWN))
	psd.c = 3; psd.r = 3
	psd.phase = {"type": "bouncing", "t": 0.0}
	var sd_started: bool = psd._try_start_rise()
	failures += _check("down-spike: rise STARTS (enter the spikes)", sd_started and psd.phase["type"] == "rising")
	psd.phase["t"] = C.JUMP_RISE_S
	psd._tick_rising(0.001)   # complete the rise -> enters the spike cell
	failures += _check("down-spike: dies on entry after rising in", psd.phase["type"] == "dead")

	# But LANDING on top of a SPIKE_DOWN is safe (walkable ceiling).
	var wsd2 := World.new(_mechanics_level())
	wsd2.set_cell(3, 3, Levels.tile(C.SPIKE_DOWN))
	var psd2 := Player.new()
	psd2.setup(wsd2)
	psd2.c = 3; psd2.r = 3
	psd2._begin_cell()
	failures += _check("landing on down-spike top is safe", psd2.phase["type"] != "dead")

	# GATE_UP overhead: rise passes UP through it, then SETTLES/bounces on it
	# (does not fall back down through the one-way gate).
	var wgu := World.new(_mechanics_level())
	wgu.set_cell(3, 2, Levels.tile(C.GATE_UP))
	var pgu := Player.new()
	pgu.setup(wgu)
	pgu.c = 3; pgu.r = 3
	pgu.phase = {"type": "bouncing", "t": 0.0}
	pgu._try_start_rise()
	pgu.phase["t"] = C.JUMP_RISE_S
	pgu._tick_rising(0.001)   # completes rise into the gate cell (row 2)
	failures += _check("gate_up: settles on the gate (row 3->2, bouncing)", pgu.r == 2 and pgu.phase["type"] == "bouncing")

	# SPIKE_UPDOWN overhead: rising into it also enters & dies on the underside.
	var ws2 := World.new(_mechanics_level())
	var pspk2 := Player.new()
	pspk2.setup(ws2)
	ws2.set_cell(3, 2, Levels.tile(C.SPIKE_UPDOWN))
	pspk2.c = 3; pspk2.r = 3
	pspk2.phase = {"type": "bouncing", "t": 0.0}
	pspk2._try_start_rise()
	pspk2.phase["t"] = C.JUMP_RISE_S
	pspk2._tick_rising(0.001)
	failures += _check("spike_updown overhead -> dead on entry", pspk2.phase["type"] == "dead")


	# Landing on up-spikes (from above) is fatal.
	var ws3 := World.new(_mechanics_level())
	var pspk3 := Player.new()
	pspk3.setup(ws3)
	ws3.set_cell(3, 3, Levels.tile(C.SPIKE))
	pspk3.c = 3; pspk3.r = 3
	pspk3._begin_cell()
	failures += _check("landing on up-spike -> dead", pspk3.phase["type"] == "dead")

	# Moving into a spiked vertical wall is fatal.
	var ws4 := World.new(_mechanics_level())
	ws4.set_right_edge(3, 3, Levels.spike_wall_edge())
	var pspk4 := Player.new()
	pspk4.setup(ws4)
	pspk4.c = 3; pspk4.r = 3
	pspk4.phase = {"type": "bouncing", "t": 0.0}
	pspk4._try_hop(1)  # hop right into the spiked wall
	failures += _check("hop into spiked wall -> dead", pspk4.phase["type"] == "dead")

	# AUTO-RISE: after starting a rise, finishing a row continues rising with NO
	# jump held (used to require holding jump).
	var par := Player.new()
	par.setup(World.new(Levels.test_arena()))
	par.c = 3; par.r = 5   # clear column upward in the scatter map
	par.phase = {"type": "bouncing", "t": 0.0}
	par._try_start_rise()
	par.phase["t"] = C.JUMP_RISE_S
	par._tick_rising(0.001)  # no input device -> jump not held
	failures += _check("auto-rise continues without holding jump", par.phase["type"] == "rising" and par.r == 4)

	# NORMAL jump + side press: the shift is DEFERRED to the top of the rise
	# (rises one row, THEN shifts) so the visual matches the logical row (no snap).
	var p5 := Player.new()
	p5.setup(World.new(Levels.test_arena()))   # spawn (0,5), open ceiling above
	p5.jump_shift_used = false
	p5.air_shift_dir = 0
	var rose: bool = p5._try_start_rise()
	failures += _check("rise starts from (0,5)", rose and p5.phase["type"] == "rising")
	var row_before: int = p5.r
	p5.air_shift_dir = 1
	p5.jump_shift_used = true
	p5.phase["t"] = C.JUMP_RISE_S            # complete the rise step
	p5._tick_rising(0.001)
	failures += _check("normal side press -> air_shift AFTER rising one row", p5.phase["type"] == "air_shift" and p5.r == row_before - 1)

	# SPIKE DODGE: if the cell we're about to rise into is deadly spikes, a side
	# press peels off IMMEDIATELY from the current row (survive, don't rise in).
	var pdz := World.new(_mechanics_level())
	pdz.set_cell(3, 2, Levels.tile(C.SPIKE_DOWN))   # spike above (3,3)
	var pd := Player.new()
	pd.setup(pdz)
	pd.c = 3; pd.r = 3
	pd._try_start_rise()
	var dz_row: int = pd.r
	pd.air_shift_dir = -1
	pd.jump_shift_used = true
	pd._tick_rising(0.001)   # early in the rise; spike overhead -> dodge now
	failures += _check("spike-dodge side press -> air_shift from current row", pd.phase["type"] == "air_shift" and pd.r == dz_row)

	# AIR-SHIFT LANDING: shifting into a cell that HAS a floor lands you on it.
	# Use a synthetic level with a plain RED platform at the landing cell so the
	# result is a clean bounce (test_arena's (1,3) is now ICE -> would glide).
	var lw := World.new(_ice_strip_level())  # has RED at (1,3)
	var p7 := Player.new()
	p7.setup(lw)
	p7.c = 0; p7.r = 3
	p7._begin_air_shift(1)
	p7.phase["t"] = C.HOP_S
	p7._tick_air_shift(0.001)
	failures += _check("shift onto a platform -> lands (bouncing)", p7.phase["type"] == "bouncing")
	failures += _check("landed on (1,3)", p7.c == 1 and p7.r == 3)

	# falling is uncontrollable: column unchanged across a fall step
	var p6 := Player.new()
	p6.setup(World.new(Levels.test_arena()))
	p6.c = 4; p6.r = 0
	p6._begin_fall()
	var col_before: int = p6.c
	p6.phase["t"] = C.FALL_S
	p6._tick_falling(0.001)
	failures += _check("fall keeps same column", p6.c == col_before)

	# ICE SLIDE: arriving on ice while moving sideways starts a slide in that dir
	# AND begins gliding (flat hop) rather than bouncing in place.
	var iw := World.new(_ice_strip_level())
	var pice := Player.new()
	pice.setup(iw)
	pice.c = 2; pice.r = 3              # step onto ice (2,3) moving RIGHT
	pice._begin_cell(1)
	failures += _check("arriving on ice moving right -> slide_dir = +1", pice.slide_dir == 1)
	failures += _check("ice arrival -> gliding (flat hop), not bouncing", pice.phase["type"] == "hopping" and pice.phase.get("flat", false))

	# RED arrival with no key held -> just bounces (no auto-slide on non-ice).
	var rw := World.new(_ice_strip_level())
	var pred := Player.new()
	pred.setup(rw)
	pred.c = 1; pred.r = 3              # RED at (1,3)
	pred._begin_cell(1)                 # arrival momentum ignored on non-ice w/o held key
	failures += _check("red arrival w/o held key -> bouncing, slide 0", pred.phase["type"] == "bouncing" and pred.slide_dir == 0)

	# fruit collected on entering its cell; exit opens only when all gone
	var w2 := World.new(Levels.test_arena())
	for fp in _fruit_cells():
		w2.collect_fruit(fp.x, fp.y)
	failures += _check("all fruit collected -> 0 remaining", w2.fruits_remaining == 0)
	failures += _check("exit opens after all fruit gone", w2.exit_open == true)

	# ===== SOLVABILITY: BFS reachability under real movement rules =====
	var reach := _reachable_cells(world)
	var all_reachable := true
	for fp in _fruit_cells():
		var ok: bool = reach.has(_key(fp.x, fp.y))
		all_reachable = all_reachable and ok
		failures += _check("fruit reachable @ (%d,%d)" % [fp.x, fp.y], ok)
	var exit_ok: bool = reach.has(_key(world.exit_pos["c"], world.exit_pos["r"]))
	failures += _check("exit reachable @ (%d,%d)" % [world.exit_pos["c"], world.exit_pos["r"]], exit_ok)

	# ===== CAMPAIGN: every real level must be fully solvable =====
	var campaign: Array = Levels.campaign()
	for i in range(campaign.size()):
		var cw := World.new(campaign[i])
		var creach := _reachable_cells(cw)
		var lname: String = cw.level["name"]
		# every fruit reachable
		var fcells := _scan_fruit_cells(cw)
		failures += _check("L%d '%s' has fruit" % [i + 1, lname], fcells.size() > 0)
		var solvable := true
		for fp in fcells:
			if not creach.has(_key(fp.x, fp.y)):
				solvable = false
		# exit reachable
		if not creach.has(_key(cw.exit_pos["c"], cw.exit_pos["r"])):
			solvable = false
		failures += _check("L%d '%s' fully solvable (%d fruit)" % [i + 1, lname, fcells.size()], solvable)

	# ===== TILE MECHANICS (synthetic level) =====
	var mw := World.new(_mechanics_level())
	failures += _check("ice at (2,3)", mw.effective_floor(2, 3) == C.ICE)
	failures += _check("bumper at (5,4)", mw.effective_floor(5, 4) == C.BUMPER)
	failures += _check("brick at (6,4)", mw.effective_floor(6, 4) == C.BRICK)
	failures += _check("green present at (4,2)", mw.effective_floor(4, 2) == C.GREEN)
	for i in range(C.GREEN_DURABILITY):
		mw.decay_green(4, 2)
	failures += _check("green decayed to null", mw.effective_floor(4, 2) == null)
	mw.hit_brick(6, 4)
	failures += _check("brick broken to null", mw.effective_floor(6, 4) == null)
	failures += _check("wall blocks 0->1 on row3", mw.can_cross_horizontal(0, 1, 3) == false)
	failures += _check("open crosses 6->7 on row3", mw.can_cross_horizontal(6, 7, 3) == true)

	# ===== TRAMPOLINE: landing auto-launches into a rise (no jump press) =====
	var tw := World.new(_mechanics_level())
	tw.set_cell(3, 4, Levels.tile(C.TRAMPOLINE))
	var ptr := Player.new()
	ptr.setup(tw)
	ptr.c = 3; ptr.r = 4
	ptr._begin_cell()
	failures += _check("landing on trampoline -> rising", ptr.phase["type"] == "rising")

	# ===== SHRINK: in-place bounces (not just landings) shorten it =====
	var kw := World.new(_mechanics_level())
	kw.set_cell(3, 5, Levels.tile(C.SHRINK))   # full durability (3)
	var pkw := Player.new()
	pkw.setup(kw)
	pkw.c = 3; pkw.r = 5
	pkw._begin_cell()   # first landing -> decays 3->2
	var d_after_land: int = kw.cell_at(3, 5).get("floorDurability", -1)
	failures += _check("shrink decays on landing (3->2)", d_after_land == 2)
	pkw.phase = {"type": "bouncing", "t": C.BOUNCE_S}
	pkw._handle_bounce_landing(0)   # an in-place bounce -> decays 2->1
	failures += _check("shrink decays on in-place bounce (2->1)", kw.cell_at(3, 5).get("floorDurability", -1) == 1)

	# ===== SHRINK durability override: "K1" starts shortest (1 -> gone) =====
	# Find BOUNCERS by NAME (campaign order changes during debugging).
	var w4 := World.new(Levels.level_bouncers())
	failures += _check("BOUNCERS top-row shrink starts at 1", w4.cell_at(1, 0).get("floorDurability", -1) == 1)

	# ===== WOOD: supports one landing, then breaks when Bumpy leaves =====
	var dw := World.new(_mechanics_level())
	dw.set_cell(3, 4, Levels.tile(C.WOOD))
	dw.set_cell(3, 5, Levels.tile(C.RED))
	var pwd := Player.new()
	pwd.setup(dw)
	pwd.c = 3; pwd.r = 4
	pwd._begin_cell()                 # land on wood (still intact)
	failures += _check("wood intact after landing", dw.effective_floor(3, 4) == C.WOOD)
	pwd._begin_fall()                 # leave it -> should break
	failures += _check("wood breaks when leaving (-> null)", dw.effective_floor(3, 4) == null)

	# ===== BEE: moves, hit-tests, and BOUNCES off tiles/edges =====
	var bworld := World.new(_ice_strip_level())  # has floors at row 3
	var bee := Bee.new()
	bee.setup({"start": Vector2i(4, 1), "dir": Vector2(1, 0), "speed": 3.0}, bworld)
	var start_pos: Vector2 = bee.pos
	failures += _check("bee starts hitting its start point", bee.hits(start_pos))
	failures += _check("bee doesn't hit a far point", not bee.hits(start_pos + Vector2(500, 500)))
	bee.tick(0.2)
	failures += _check("bee moved after tick", bee.pos.distance_to(start_pos) > 1.0)
	# bee never leaves the play field: run many ticks, assert it stays in-bounds
	var escaped := false
	for i in range(600):
		bee.tick(1.0 / 60.0)
		if bee.pos.x < -1 or bee.pos.x > C.VIEW_W + 1 or bee.pos.y < C.cell_top(0) - 1 or bee.pos.y > C.cell_top(C.ROWS) + 1:
			escaped = true
			break
	failures += _check("bee stays within the play field (bounces)", not escaped)
	bee.queue_free()

	# ===== INPUT-DRIVEN regression (LAST: presses a key, pollutes the frame) =====
	# Jump under a spike_updown ceiling STARTS a rise (into the spikes); completing
	# the rise kills on entry. Pressing Down mid-rise instead escapes safely.
	var ws2b := World.new(_mechanics_level())
	ws2b.set_cell(3, 2, Levels.tile(C.SPIKE_UPDOWN))
	ws2b.set_cell(3, 3, Levels.tile(C.RED))
	var pspk2b := Player.new()
	pspk2b.setup(ws2b)
	pspk2b.c = 3; pspk2b.r = 3
	pspk2b.phase = {"type": "bouncing", "t": 0.0}
	Input.action_press("bumpy_jump")
	pspk2b._tick_bouncing(0.001)
	Input.action_release("bumpy_jump")
	failures += _check("jump under spikes starts a rise", pspk2b.phase["type"] == "rising")
	pspk2b.phase["t"] = C.JUMP_RISE_S
	pspk2b._tick_rising(0.001)
	failures += _check("rising into overhead spikes -> dead", pspk2b.phase["type"] == "dead")

	# Down mid-rise under spikes escapes (cancels the rise, falls back safely).
	var wsc := World.new(_mechanics_level())
	wsc.set_cell(3, 2, Levels.tile(C.SPIKE_DOWN))
	wsc.set_cell(3, 3, Levels.tile(C.RED))
	var pesc := Player.new()
	pesc.setup(wsc)
	pesc.c = 3; pesc.r = 3
	pesc.phase = {"type": "rising", "t": 0.05}
	Input.action_press("bumpy_down")
	pesc._tick_rising(0.001)
	Input.action_release("bumpy_down")
	failures += _check("Down mid-rise escapes spikes (falls, not dead)", pesc.phase["type"] == "falling")

	# GATE_DOWN: pressing Down WHILE BOUNCING (not just on the landing frame) drops through.
	var gw := World.new(_mechanics_level())
	gw.set_cell(3, 2, Levels.tile(C.GATE_DOWN))
	gw.set_cell(3, 4, Levels.tile(C.RED))   # landing spot below
	var pgd := Player.new()
	pgd.setup(gw)
	pgd.c = 3; pgd.r = 2
	pgd.phase = {"type": "bouncing", "t": 0.1}   # already bouncing on the gate
	Input.action_press("bumpy_down")
	pgd._tick_bouncing(0.001)
	Input.action_release("bumpy_down")
	# Down drops him off the gate: he leaves row 2 (now descending, not bouncing on the gate).
	failures += _check("gate_down: Down while bouncing starts a descent", pgd.r > 2 or pgd.phase["type"] == "falling")

	# TELEPORT: two-stage animation (absorb at source, relocate, emerge, launch).
	var tpw := World.new(_mechanics_level())
	tpw.set_cell(2, 5, Levels.tile(C.TELEPORT))
	tpw.set_cell(6, 5, Levels.tile(C.TELEPORT))
	var ptp := Player.new()
	ptp.setup(tpw)
	ptp.c = 2; ptp.r = 5
	ptp._do_teleport()
	failures += _check("teleport: enters 'in' stage at source", ptp.phase["type"] == "teleporting" and ptp.phase["stage"] == "in" and ptp.c == 2)
	ptp.phase["t"] = C.TELEPORT_IN_S
	ptp._tick_teleport(0.001)   # finish absorb -> relocate to next teleporter (6,5)
	failures += _check("teleport: relocates to next portal, 'out' stage", ptp.c == 6 and ptp.r == 5 and ptp.phase["stage"] == "out")
	ptp.phase["t"] = C.TELEPORT_OUT_S
	ptp._tick_teleport(0.001)   # finish emerge -> launch up (rising) or bounce
	failures += _check("teleport: launches after emerge", ptp.phase["type"] in ["rising", "bouncing"])

	# TELEPORT auto-fires on a bounce landing (arriving sideways or after a blocked
	# launch) — no dead-bounce on the portal.
	var trw := World.new(_mechanics_level())
	trw.set_cell(2, 5, Levels.tile(C.TELEPORT))
	trw.set_cell(6, 5, Levels.tile(C.TELEPORT))
	var ptr2 := Player.new()
	ptr2.setup(trw)
	ptr2.c = 6; ptr2.r = 5
	ptr2._handle_bounce_landing(0)   # a bounce cycle completing on the portal
	failures += _check("teleport: bounce landing on portal auto-teleports", ptr2.phase["type"] == "teleporting")

	# FAKE FRUIT: cosmetic — not counted, not collectible.
	var fkw := World.new(_mechanics_level())
	var base_fruits := fkw.fruits_remaining
	fkw.set_cell(3, 5, {"floor": C.RED, "content": {"kind": "fruit", "fruit": "pug", "fake": true}})
	var fkw2 := World.new(fkw.level)   # re-scan with the fake in place
	failures += _check("fake fruit not counted in fruits_remaining", fkw2.fruits_remaining == base_fruits)
	failures += _check("fake fruit cannot be collected", fkw2.collect_fruit(3, 5) == false)

	print("\n==== SIM TEST: %s (%d failures) ====" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)

# ---- map data shared with the level definition ----
func _fruit_cells() -> Array:
	return [Vector2i(5,5), Vector2i(3,4), Vector2i(1,3), Vector2i(5,3), Vector2i(3,2), Vector2i(6,1)]

# Auto-discover all REAL fruit cells (fakes are cosmetic; not required to win).
func _scan_fruit_cells(world: World) -> Array:
	var out: Array = []
	for r in range(world.level["rows"]):
		for c in range(world.level["cols"]):
			var content = world.cell_at(c, r).get("content")
			if content != null and content.get("kind") == "fruit" and not content.get("fake", false):
				out.append(Vector2i(c, r))
	return out

# ---- BFS reachability over RESTING cells under the real movement rules ----
# A "resting cell" is one Bumpy can come to rest on. Successors model:
#   * ground/side hop to an adjacent same-row cell, then settle (fall to floor)
#   * jump: rise straight up cell-by-cell (blocked by row-0 ceiling or a solid
#     tile above); at each row passed through, optionally shift ONE cell sideways
#     and settle. This mirrors player.gd exactly.
func _reachable_cells(world: World) -> Dictionary:
	var start := Vector2i(world.spawn_pos["c"], world.spawn_pos["r"])
	var seen := {}
	var queue: Array = [start]
	seen[_key(start.x, start.y)] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for nxt in _successors(world, cur):
			if nxt != null and not seen.has(_key(nxt.x, nxt.y)):
				seen[_key(nxt.x, nxt.y)] = true
				queue.append(nxt)
	# Add cells traversed IN THE AIR (mid-jump / mid-fall). A floating fruit is
	# collected while passing through its cell, so those count as reachable too.
	var air := {}
	for k in seen.keys():
		var parts: PackedStringArray = String(k).split(",")
		var col := int(parts[0])
		var row := int(parts[1])
		# jump: rising straight up from this rest cell until a solid ceiling
		var rr := row
		while rr > 0:
			var above = world.effective_floor(col, rr - 1)
			if above != null and above != C.ARROW_UP and above != C.GATE_UP:
				break
			rr -= 1
			air[_key(col, rr)] = true
			# from each air cell you can also air-shift sideways one cell then fall,
			# passing through that neighbour column downward
			for d in [-1, 1]:
				if world.can_cross_horizontal(col, col + d, rr):
					var fr := rr
					while fr < world.level["rows"] and world.effective_floor(col + d, fr) == null:
						air[_key(col + d, fr)] = true
						fr += 1
	for k in air.keys():
		seen[k] = true
	return seen

# Destructible floors can be worn away (shrink/green) or broken (wood), so Bumpy
# can also fall THROUGH them to reach cells below.
const _DESTRUCTIBLE := ["shrink", "green", "wood"]

func _successors(world: World, cell: Vector2i) -> Array:
	var c := cell.x
	var r := cell.y
	var out: Array = []
	# If standing on a destructible tile, we can wear it away and drop through.
	# GATE_DOWN lets us press Down to descend. Both open a downward route.
	var here = world.effective_floor(c, r)
	if here in _DESTRUCTIBLE or here == C.GATE_DOWN:
		out.append(_settle_through(world, c, r + 1))
	# On a TELEPORT tile: pressing Down chains to the NEXT teleporter (launched up
	# out of it). BFS transitively reaches the whole chain; the air-rise loop then
	# collects fruits stacked above each teleporter exit.
	if here == C.TELEPORT:
		out.append(world.next_teleporter(c, r))
	# side hops
	for dir in [-1, 1]:
		if world.can_cross_horizontal(c, c + dir, r):
			out.append(_settle(world, c + dir, r))
	# jump rises
	var rr := r
	while rr > 0:
		var above = world.effective_floor(c, rr - 1)
		if above == C.GATE_UP:
			# rising THROUGH a one-way up gate: you settle/bounce ON it, so it's a
			# reachable rest cell — then the rise stops there.
			out.append(Vector2i(c, rr - 1))
			break
		if above != null and above != C.ARROW_UP:
			break  # solid/brick overhead blocks the rise
		rr -= 1  # now resting-in-air at (c, rr)
		for dir in [-1, 1]:
			if world.can_cross_horizontal(c, c + dir, rr):
				out.append(_settle(world, c + dir, rr))
	return out

# Fall straight down from (col,row) until a non-deadly floor; null if death/void.
# Landing on a TELEPORT relocates to the NEXT teleporter (chain-resolved, so the
# rest position reported is where Bumpy ends up and can act from).
func _settle(world: World, col: int, row: int):
	var rr := row
	while rr < world.level["rows"]:
		var f = world.effective_floor(col, rr)
		if f != null:
			if f == C.SPIKE or f == C.SPIKE_UPDOWN:
				return null  # landing on up-spikes is fatal
			if f == C.TELEPORT:
				return _resolve_teleport(world, col, rr)
			return Vector2i(col, rr)
		rr += 1
	return null  # fell off the bottom

# Follow the teleporter chain from (col,row): each teleport launches you up out
# of the next one. Return the cell Bumpy ends up resting/acting from. Guards
# against cycles by bounding the number of hops.
func _resolve_teleport(world: World, col: int, row: int):
	var cur := Vector2i(col, row)
	for _i in range(world.teleporters().size() + 1):
		var dest = world.next_teleporter(cur.x, cur.y)
		if dest == null:
			return cur   # lone teleporter -> just rest here
		cur = dest
		# launched UP out of dest: the exit teleporter cell itself is the landing
		# (you bounce on it), so return it as the reachable rest cell.
		return cur
	return cur

# Like _settle but the FIRST cell may be a destructible floor we're dropping
# into (we already committed to falling through the one we stood on).
func _settle_through(world: World, col: int, row: int):
	return _settle(world, col, row)

func _row_empty(world: World, row: int) -> bool:
	for c in range(world.level["cols"]):
		if world.effective_floor(c, row) != null:
			return false
	return true

func _key(c: int, r: int) -> String:
	return "%d,%d" % [c, r]

# ---- synthetic level exercising every tile/wall mechanic ----
func _mechanics_level() -> Dictionary:
	var cols := C.COLS
	var rows := C.ROWS
	var cells: Array = []
	for i in range(cols * rows):
		cells.append(Levels.empty_cell())
	cells[3 * cols + 2] = Levels.tile(C.ICE)
	cells[4 * cols + 5] = Levels.tile(C.BUMPER)
	cells[4 * cols + 6] = Levels.tile(C.BRICK)
	cells[2 * cols + 4] = Levels.fruit("cake", C.GREEN)  # also re-tests the factory fix
	var edges: Array = []
	for i in range((cols - 1) * rows):
		edges.append(Levels.open_edge())
	edges[3 * (cols - 1) + 0] = Levels.wall_edge()  # wall on 0|1 at row 3
	return {"id": 99, "name": "MECH", "cols": cols, "rows": rows, "cells": cells, "rightEdges": edges}

# ---- synthetic ice strip: red at col1, ice at cols 2-4, on row 3 ----
func _ice_strip_level() -> Dictionary:
	var cols := C.COLS
	var rows := C.ROWS
	var cells: Array = []
	for i in range(cols * rows):
		cells.append(Levels.empty_cell())
	cells[3 * cols + 1] = Levels.tile(C.RED)
	cells[3 * cols + 2] = Levels.tile(C.ICE)
	cells[3 * cols + 3] = Levels.tile(C.ICE)
	cells[3 * cols + 4] = Levels.tile(C.ICE)
	var edges: Array = []
	for i in range((cols - 1) * rows):
		edges.append(Levels.open_edge())
	return {"id": 98, "name": "ICE", "cols": cols, "rows": rows, "cells": cells, "rightEdges": edges}

func _advance(p: Player, secs: float) -> void:
	var step := 1.0 / 60.0
	var t := 0.0
	while t < secs:
		p.tick(step)
		t += step

func _check(label: String, cond: bool) -> int:
	print(("  ok   " if cond else "  FAIL ") + label)
	return 0 if cond else 1
