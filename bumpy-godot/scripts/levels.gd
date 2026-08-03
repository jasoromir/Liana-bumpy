extends RefCounted
class_name Levels
## Level-authoring helpers + level definitions.
## Faithful port of src/levels/types.ts (helpers) and src/levels/test-arena.ts.
##
## All factory functions are static so you can call e.g. Levels.floor("ice").

# --- Cell factories ---
static func empty_cell() -> Dictionary:
	return {"floor": null, "content": null}

static func tile(f: String, content = null) -> Dictionary:
	var c := {"floor": f, "content": content}
	if f == C.GREEN:
		c["floorDurability"] = C.GREEN_DURABILITY
	if f == C.SHRINK:
		c["floorDurability"] = C.SHRINK_DURABILITY
	if f == C.BRICK or f == C.WOOD:
		c["floorBroken"] = false
	return c

# NOTE: content factories route through tile() so a floor under content
# (e.g. a fruit on a green/brick tile) still gets floorDurability/floorBroken
# initialized. The original TS fruit() helper missed this, which made a
# green floor under a fruit read as already-decayed.
static func fruit(kind := "strawberry", f = null) -> Dictionary:
	var content := {"kind": "fruit", "fruit": kind}
	return tile(f, content) if f != null else {"floor": null, "content": content}

static func spawn(f = C.RED) -> Dictionary:
	var content := {"kind": "spawn"}
	return tile(f, content) if f != null else {"floor": null, "content": content}

static func exit(f = C.RED) -> Dictionary:
	var content := {"kind": "exit"}
	return tile(f, content) if f != null else {"floor": null, "content": content}

# --- Edge factories ---
static func open_edge() -> Dictionary:
	return {"wall": null}

static func wall_edge() -> Dictionary:
	return {"wall": C.WALL_SOLID}

static func gate_edge(open := true) -> Dictionary:
	return {"wall": C.WALL_GATE, "gateOpen": open}

static func spike_wall_edge() -> Dictionary:
	return {"wall": C.WALL_SPIKE}

# Directional vertical gates: only crossable one way.
static func gate_lr_edge() -> Dictionary:  # only left -> right
	return {"wall": C.WALL_GATE_LR}
static func gate_rl_edge() -> Dictionary:  # only right -> left
	return {"wall": C.WALL_GATE_RL}

# --- Test arena: open "scatter" map (matches the reference screenshot) ---
#
# Open ceiling (row 0 empty), scattered platforms each holding a collectible,
# reached by jumping up and tapping sideways to land on them. Full ground row
# so Bumpy can always reposition. No walls — nothing blocks the spawn column.
# Every fruit + the exit is BFS-verified reachable (see sim_test.gd).
#
# col:    0    1    2    3    4    5    6    7
# Row 0:  .    .    .    .    .    .    .    .      (open ceiling)
# Row 1:  .    .    .    .    .    .    Rf   .      drum
# Row 2:  .    .    .    Rf   .    .    .    .      cake
# Row 3:  .    Rf   .    .    .    Rf   .    .      cherry / lollipop
# Row 4:  .    .    .    Rf   .    .    .    .      icecream
# Row 5:  S    R    R    R   Rf    R    R    E      strawberry on ground
static func test_arena() -> Dictionary:
	var cols := C.COLS
	var rows := C.ROWS
	var cells: Array = []
	for i in range(cols * rows):
		cells.append(empty_cell())
	var set_cell := func(c: int, r: int, v: Dictionary) -> void:
		cells[r * cols + c] = v

	# row 5 (bottom) — full ground, spawn left, exit right.
	# Cols 2-3 are ICE so you can test sliding along the floor: reach it moving
	# sideways and you glide to the end of the ice unless you press Up.
	for c in range(cols):
		set_cell.call(c, 5, tile(C.RED))
	set_cell.call(2, 5, tile(C.ICE))
	set_cell.call(3, 5, tile(C.ICE))
	set_cell.call(0, 5, spawn(C.RED))
	set_cell.call(7, 5, exit(C.RED))
	set_cell.call(5, 5, fruit("strawberry", C.RED))  # moved off ice

	# scattered single-cell platforms, each with a fruit
	set_cell.call(3, 4, fruit("icecream", C.RED))
	set_cell.call(1, 3, fruit("cherry", C.ICE))     # ice: land sliding to test slide
	set_cell.call(5, 3, fruit("lollipop", C.RED))
	set_cell.call(3, 2, fruit("cake", C.RED))
	set_cell.call(6, 1, fruit("drum", C.RED))

	# hazard tiles (off the critical path) to exercise new mechanics:
	set_cell.call(6, 4, tile(C.SPIKE))          # up-only spikes: deadly to land on
	set_cell.call(1, 1, tile(C.SPIKE_UPDOWN))   # spikes top & bottom: deadly both ways

	# edges — mostly open; one spiked vertical wall to test wall-death
	var right_edges: Array = []
	for i in range((cols - 1) * rows):
		right_edges.append(open_edge())
	var set_edge := func(c: int, r: int, e: Dictionary) -> void:
		right_edges[r * (cols - 1) + c] = e
	set_edge.call(4, 4, spike_wall_edge())  # spiked wall between (4,4)|(5,4)

	return {
		"id": 0, "name": "TEST ARENA",
		"cols": cols, "rows": rows,
		"cells": cells, "rightEdges": right_edges,
	}

# ============================================================================
# LEVEL DECODER — build a level from an ASCII picture of the grid.
# ============================================================================
# Pass 6 strings (one per row, top→bottom), each with 8 whitespace-separated
# tokens (one per column, left→right). A token is a FLOOR symbol plus optional
# marker suffixes:
#
#   FLOOR SYMBOLS          MARKERS (append to a token)
#   .  empty (air)          @  spawn is here
#   R  red (normal)         $  exit is here
#   I  ice (slide)          *  a fruit (dog) sits here
#   ^  spike (up only)
#   v  spike (down only — safe to STAND on top, deadly hit from below)
#   X  spike up+down (double, deadly both ways)
#   G  green (crumbling)
#   B  brick (break from below)
#   D  wood (dissolving)
#   T  trampoline
#   M  bumper
#   H  honey (sticky)
#   K  shrinking tile (3 lengths, then vanishes)
#   <  side-bounce LEFT     >  side-bounce RIGHT
#   {  double-side-bounce LEFT   }  double-side-bounce RIGHT
#   U  gate: pass UP through it (one-way up)
#   N  gate: press DOWN on top to drop through
#
# Examples:  "R@"=red+spawn  "R*"=red+dog  "I*"=ice+dog  "R$"=red+exit  "X"=double spike  "."=air
#
# opts (Dictionary): { "walls":[[c,r],...] solid right-edges,
#                      "spike_walls":[[c,r],...], "gates":[[c,r],...],
#                      "gates_lr":[[c,r],...] (pass L->R), "gates_rl":[[c,r],...],
#                      "bees":[ bee(...), ... ] }
const _FLOOR_SYM := {
	"R": C.RED, "I": C.ICE, "^": C.SPIKE, "v": C.SPIKE_DOWN, "X": C.SPIKE_UPDOWN,
	"G": C.GREEN, "B": C.BRICK, "D": C.WOOD, "T": C.TRAMPOLINE,
	"M": C.BUMPER, "H": C.HONEY, "K": C.SHRINK,
	"<": C.SIDE_L, ">": C.SIDE_R, "{": C.DSIDE_L, "}": C.DSIDE_R,
	"U": C.GATE_UP, "N": C.GATE_DOWN, "O": C.TELEPORT,
}
const _FRUIT_CYCLE := ["strawberry", "cake", "icecream", "lollipop", "drum", "cherry"]

static func decode(id: int, name: String, rows: Array, opts := {}) -> Dictionary:
	var b := _blank()
	var cols := C.COLS
	var fruit_i := 0
	for r in range(min(rows.size(), C.ROWS)):
		var toks: PackedStringArray = String(rows[r]).split(" ", false)
		for c in range(min(toks.size(), cols)):
			var t := toks[c]
			if t == "." or t == "":
				continue
			# Order-INDEPENDENT parse: a token mixes an optional floor symbol with
			# any markers (@ $ * % and durability digits) in any order. Scan every
			# char; the first char that's a known floor symbol is the floor, the
			# rest are markers. So "%U", "U%", "*N", "N*" all work.
			var floor_type = null
			var markers := ""
			for ch in t:
				if floor_type == null and _FLOOR_SYM.has(ch):
					floor_type = _FLOOR_SYM[ch]
				else:
					markers += ch
			var content = null
			if markers.contains("@"):
				content = {"kind": "spawn"}
			elif markers.contains("$"):
				content = {"kind": "exit"}
			elif markers.contains("%"):
				# fake (cosmetic) fruit — looks like a dog but never counts
				content = {"kind": "fruit", "fruit": _FRUIT_CYCLE[fruit_i % _FRUIT_CYCLE.size()], "fake": true}
				fruit_i += 1
			elif markers.contains("*"):
				content = {"kind": "fruit", "fruit": _FRUIT_CYCLE[fruit_i % _FRUIT_CYCLE.size()]}
				fruit_i += 1
			var cell := tile(floor_type, content) if floor_type != null else {"floor": null, "content": content}
			# Optional digit marker sets starting durability for SHRINK/GREEN tiles.
			# e.g. "K1" = shrink tile with 1 bounce left (vanishes after first bounce).
			for ch in markers:
				if ch >= "1" and ch <= "9":
					cell["floorDurability"] = int(ch)
			b["cells"][r * cols + c] = cell
	# edges
	for w in opts.get("walls", []):
		b["edges"][w[1] * (cols - 1) + w[0]] = wall_edge()
	for w in opts.get("spike_walls", []):
		b["edges"][w[1] * (cols - 1) + w[0]] = spike_wall_edge()
	for w in opts.get("gates", []):
		b["edges"][w[1] * (cols - 1) + w[0]] = gate_edge()
	for w in opts.get("gates_lr", []):
		b["edges"][w[1] * (cols - 1) + w[0]] = gate_lr_edge()
	for w in opts.get("gates_rl", []):
		b["edges"][w[1] * (cols - 1) + w[0]] = gate_rl_edge()
	b["bees"] = opts.get("bees", [])
	return _pack(id, name, b)

# ============================================================================
# CAMPAIGN — the ordered list of real, playable levels.
# main.gd plays these in order; clearing one loads the next.
# Every level here is BFS-verified solvable by sim_test.gd (campaign_levels()).
# Add more entries (toward the 12-level goal) and the test will validate them.
# ============================================================================
static func campaign() -> Array:
	# level_7 = BEEWARE (position 3). level_6 (THE MAZE) removed.
	return [level_1(), level_spike_gauntlet(), level_7(), level_hanging_spikes(), level_bouncers(), level_teleport(), level_spike_teleport(), level_gate_maze()]

# --- SPIKE TELEPORT — teleport tiles woven through a spike labyrinth, patrolled
# by a serpentine bee. S = spike up+down, T = teleport, R = red. Decoded from
# the user's R1-R6 spec. Start (3,0), exit at (3,2) (was a spike, now red+exit).
static func level_spike_teleport() -> Dictionary:
	# cols:  0    1    2    3    4    5    6    7
	return decode(6, "SPIKE TELEPORT", [  # id 6 -> reuses matcha bg (old GATE MAZE image)
		"O*  X   O   R@  O   X   O   .",    # R1
		".   O   X   O*  X   O   X   O",    # R2
		"X   X   O   R$  O   X   O*  .",    # R3  (C4 spike -> red+exit)
		".   O*  X   O   X   O   X   O",    # R4
		"O   X   O   X   O*  X   O   .",    # R5
		"X   O   X   O   X   O   X   O*",   # R6
	], {
		"gates_rl": [[2, 0]],   # GR: right edge of C3,R1
		"gates_lr": [[3, 0]],   # GL: right edge of C4,R1
		# Two serpentine bees on the SAME path but starting at opposite ends, so
		# they travel in reverse of each other (both ping-pong).
		"bees": [
			bee_path([
				Vector2i(0,5), Vector2i(7,5), Vector2i(7,4), Vector2i(0,4),
				Vector2i(0,3), Vector2i(7,3), Vector2i(7,2), Vector2i(0,2),
				Vector2i(0,1), Vector2i(7,1), Vector2i(7,0), Vector2i(4,0),
			], 4.0),
			bee_path([
				Vector2i(4,0), Vector2i(7,0), Vector2i(7,1), Vector2i(0,1),
				Vector2i(0,2), Vector2i(7,2), Vector2i(7,3), Vector2i(0,3),
				Vector2i(0,4), Vector2i(7,4), Vector2i(7,5), Vector2i(0,5),
			], 4.0),
		],
	})

# --- GATE MAZE — dense grid of floor gates (U=down->up, N=up->down) with
# directional vertical gates on the edges. Real fruits (*) vs fake decoys (%).
# Decoded from the user's R1-R6 spec. Start bottom-right, exit at (6,1).
static func level_gate_maze() -> Dictionary:
	# cols:  0    1    2    3    4    5    6    7
	return decode(8, "GATE MAZE", [  # id 8 -> japan background
		"%U  U   %U  U   *N  *N  *N  *U",   # R1
		"%U  *U  U   *U  U   N   *U$ U",    # R2  (exit at C7)
		"*U  U   %U  *N  U   *U  U   *U",   # R3
		"*U  *U  *U  N   *N  N   *U  U",    # R4
		"N   *U  U   *N  N   %U  U   %U",   # R5
		"*N  U   *N  N   *N  %U  U   N@",   # R6  (start at C8)
	], {
		# GLR = left->right vertical gate on that cell's RIGHT edge -> [c,r]
		"gates_lr": [
			[0,0],[1,0],[3,0],[4,0],[5,0],           # R1: C1,C2,C4,C5,C6
			[1,1],[2,1],[3,1],[4,1],[5,1],           # R2: C2,C3,C4,C5,C6
			[0,2],[4,2],[5,2],[6,2],                 # R3: C1,C5,C6,C7
			[6,3],                                   # R4: C7
			[1,4],[3,4],[6,4],                       # R5: C2,C4,C7
			[0,5],                                   # R6: C1
		],
		# GRL = right->left vertical gate on that cell's RIGHT edge -> [c,r]
		"gates_rl": [
			[2,0],[6,0],                             # R1: C3,C7
			[0,1],[6,1],                             # R2: C1,C7
			[1,2],[2,2],[3,2],                       # R3: C2,C3,C4
			[0,3],[1,3],[2,3],[3,3],[4,3],[5,3],     # R4: C1,C2,C3,C4,C5,C6
			[0,4],[2,4],[4,4],[5,4],                 # R5: C1,C3,C5,C6
			[1,5],[2,5],[3,5],[4,5],[5,5],[6,5],     # R6: C2,C3,C4,C5,C6,C7
		],
	})

# --- TELEPORT MAZE — dense spike/shrink grid traversed via teleport tiles ---
# 6 teleporters (O) chain in reading order (wrapping). Falling into one launches
# you up out of the next. Nearly every cell has a spiked right-edge, so lateral
# movement is lethal — you route vertically and via teleporters.
static func level_teleport() -> Dictionary:
	# cols:  0     1     2   3     4   5     6   7
	return decode(5, "TELEPORT MAZE", [
		"v   K2@ .   K2  .   K2  .   v",   # r0  (was v* — (0,0) fruit unreachable, now decorative)
		"O   K2* .   K2* .   K2* .   O*",  # r1
		"U*  K2  .   K2  .   K2  .   *",   # r2
		"O*  K2  .   K2* .   K2  .   O",   # r3
		"*   K2* .   K2  .   K2* .   .",   # r4
		"O   R$  R   R   R   R   O   .",   # r5
	], {
		"spike_walls": [
			[0,0],[1,0],[3,0],[5,0],[6,0],
			[0,1],[1,1],[2,1],[3,1],[4,1],[5,1],[6,1],
			[6,2],
			[0,3],[1,3],[2,3],[3,3],[4,3],[5,3],[6,3],
			[0,4],[1,4],[2,4],[3,4],[4,4],[5,4],[6,4],
			[0,5],[2,5],[4,5],[6,5],
		],
		# (C1,R3) right edge: vertical gate, only crossable left->right.
		"gates_lr": [[0,2]],
	})

# --- BOUNCERS — decoded from reference bumpy_bouncers.png ---
# Showcases the new tiles: shrinking (K), directional gates (U/N + L/R wall
# gates), side-bounce ledges (< >) and double-side-bounce (} {).
# Row1(r0): red spawn, shrink tiles across, red.
# Row2(r1): up-spikes in pairs.
# Row3(r2): gates + double-bouncers in the middle, red bases at the flanks.
# Row5(r4): side-bounce ledges, shrink(mid), ice+fruit x2.
static func level_bouncers() -> Dictionary:
	# cols:  0    1    2    3    4    5    6    7
	return decode(4, "BOUNCERS", [
		"R@ K1 K1 K1 K1 K1 K1 R",    # r0: spawn; shrink tiles START SHORTEST (1 bounce -> gone); red
		".  ^  ^  .  .  ^  ^  .",    # r1: up-spike pairs
		"R$  R  U* {* }  N  R  R",    # r2: exit; gate-up+dog; dbl-bounce L+dog (col3); dbl-bounce R (col4); gate-down
		".  .  .  .  .  .  .  .",    # r3: open
		".  <  K  I* I* K  >  .",    # r4: side-bounces, shrink(mid), ice+dogs
		".  .  .  .  .  .  .  .",   #  r5: empty 
	], {
		# directional VERTICAL gates flanking the middle (from the reference):
		#   right side of the gate-up cell blocks except right->left
		#   right side of the dbl-bounce-L cell allows only left->right
		"gates_rl": [[2, 2]],
		"gates_lr": [[4, 2]],
	})

# Builder helper: returns {cells, edges, bees} pre-sized so each level body is
# just a list of placements.
static func _blank() -> Dictionary:
	var cols := C.COLS
	var rows := C.ROWS
	var cells: Array = []
	for i in range(cols * rows):
		cells.append(empty_cell())
	var edges: Array = []
	for i in range((cols - 1) * rows):
		edges.append(open_edge())
	return {"cells": cells, "edges": edges, "bees": []}

static func _pack(id: int, name: String, b: Dictionary) -> Dictionary:
	return {
		"id": id, "name": name,
		"cols": C.COLS, "rows": C.ROWS,
		"cells": b["cells"], "rightEdges": b["edges"],
		"bees": b.get("bees", []),
	}

# Bee enemy: starts at cell `start`, flies in direction `dir`, and BOUNCES off
# tiles / walls / field edges (respects level layout). speed ~cells/sec.
static func bee(start: Vector2i, dir: Vector2, speed := 3.0) -> Dictionary:
	return {"start": start, "dir": dir, "speed": speed}

# Bee that follows an explicit list of cell waypoints, then ping-pongs back
# (reverses at the ends). Use for a hand-authored patrol route.
static func bee_path(waypoints: Array, speed := 3.0) -> Dictionary:
	return {"path": waypoints, "speed": speed}

# --- Level 1: WARM UP — teaches jump + one-tap sideways landing ---
# col:    0    1    2    3    4    5    6    7
# Row 3:  .    .    Rf   .    .    Rf   .    .     cherry / strawberry
# Row 4:  .    Rf   .    .    .    .    .    .     cake
# Row 5:  S    R    R    R    R    R    R    E
static func level_1() -> Dictionary:
	var b := _blank()
	var cols := C.COLS
	var sc := func(c: int, r: int, v: Dictionary): b["cells"][r * cols + c] = v
	for c in range(cols):
		sc.call(c, 5, tile(C.RED))
	sc.call(0, 5, spawn(C.RED))
	sc.call(7, 5, exit(C.RED))
	sc.call(1, 4, fruit("cake", C.RED))
	sc.call(2, 3, fruit("cherry", C.RED))
	sc.call(5, 3, fruit("strawberry", C.RED))
	return _pack(1, "WARM UP", b)

# NOTE: old level_2 (STEPPING UP) and level_3 (SLIP & HOP) were removed.
# Play positions 2 & 3 are now SPIKE GAUNTLET and HANGING SPIKES, which reuse
# the lvl2/lvl3 background photos via their decode() ids (2 and 3).

# NOTE: old level_4 (SPRING UP) was removed; BOUNCERS is now play position 4
# and reuses its lvl4 background (decode id=4).

# NOTE: old level_5 (THIN ICE) was removed; TELEPORT MAZE is now play position 5
# and reuses its lvl5 background (decode id=5).

# NOTE: old level_6 (THE MAZE) was removed from the campaign.

# --- Level 7: BEEWARE — flying bee enemies patrol the open air ---
# Fruits are on scattered platforms; bees fly looping patrols between them.
# Touching a bee = death. Solvability (fruit+exit reachable) is unaffected by
# bees (BFS ignores them) — but the player must TIME their moves around them.
# col:    0    1    2    3    4    5    6    7
# Row 1:  .    .    Rf   .    .    .    Rf   .     cherry / drum
# Row 2:  .    Rf   .    .    .    Rf   .    .     cake / lollipop
# Row 3:  .    .    .    Rf   .    .    .    E     icecream ; exit (7,3)
# Row 4:  .    .    .    .    .    .    .    .
# Row 5:  S    R    R    R    R    R    R    R     strawberry on ground
static func level_7() -> Dictionary:
	var b := _blank()
	var cols := C.COLS
	var sc := func(c: int, r: int, v: Dictionary): b["cells"][r * cols + c] = v
	for c in range(cols):
		sc.call(c, 5, tile(C.RED))
	sc.call(0, 5, spawn(C.RED))
	sc.call(4, 5, fruit("strawberry", C.RED))
	sc.call(2, 1, fruit("cherry", C.RED))
	sc.call(6, 1, fruit("drum", C.RED))
	sc.call(1, 2, fruit("cake", C.RED))
	sc.call(5, 2, fruit("lollipop", C.RED))
	sc.call(3, 3, fruit("icecream", C.RED))
	sc.call(7, 3, exit(C.RED))
	# bees bounce around the open air, reflecting off platforms & field edges
	b["bees"] = [
		bee(Vector2i(2, 4), Vector2(1, 0), 3.2),          # horizontal sweeper (bounces off walls)
		bee(Vector2i(5, 4), Vector2(-1, 0.6), 3.0),       # diagonal drifter
		bee(Vector2i(3, 2), Vector2(0, 1), 3.4),          # vertical bouncer
	]
	return _pack(7, "BEEWARE", b)

# --- SPIKE GAUNTLET — decoded from reference s8_spikes_fruits.gif ---
# Two rows of double-spikes (deadly both ways) sandwich the play area; fruits
# sit on the safe red/ice bases at the edges. A bee sweeps the spawn-row air.
# Built with the ASCII decoder. (id assigned by campaign() = play position.)
static func level_spike_gauntlet() -> Dictionary:
	# cols:  0    1    2    3    4    5    6    7
	return decode(2, "SPIKE GAUNTLET", [
		"R  .  .  .  .  .  .  R*",   # row0: red bases at edges, dog on right
		".  R  X  X  X  X  R* .",    # row1: double-spike wall, safe red bases either side
		"R@ .  .  .  .  .  .  R*",   # row2: spawn on left base, dog on right  (bee sweeps here)
		".  R* X  X  X  X  R* .",    # row3: double-spikes again, dogs on the flanking bases
		"R* .  .  .  .  .  .  R$",   # row4: dog left, EXIT on the safe right base
		".  I* I  I  I  I  R* .",    # row5: ground = ice strip (dog) + red bases at ends (dog)
	], {
		# Horizontal bee sweeping the row-2 open air, bouncing between the two
		# red bases (cols 0 & 7). Starts mid-right heading right so it moves AWAY
		# from spawn first, giving the player time to read its pattern.
		"bees": [bee(Vector2i(4, 2), Vector2(1, 0), 3.0)],
	})

# --- HANGING SPIKES — decoded from reference s18_spikes.png (user spec) ---
# Row1 (r0): 'bs' = down-only ceiling spikes cols0-6 (walkable on top); exit at col0.
# Rows2-5 (r1-4): open cells separated by 'V' = vertical spiked-wall edges. The
#   left/right side annotations map to which cell-boundary edges are spiked.
# Row6 (r5): all springs (trampolines); spawn col0, bee starts near col7.
# Fruits placed on the safe walkable spots (must NOT be walled into spikes).
static func level_hanging_spikes() -> Dictionary:
	# cols:  0    1    2    3    4    5    6    7
	return decode(3, "HANGING SPIKES", [
		"v$ v  v  v  v  v  v  .",    # row0: ceiling down-spikes cols0-6; exit stands on col0
		".  .  .  *  *  .  .  .",    # row1: fruits hang in the air (collected mid-jump)
		".  .  *  .  .  *  .  .",    # row2
		".  *  .  .  .  .  *  .",    # row3
		"*  .  .  .  .  .  .  *",    # row4
		"T@ T  T  T  T  T  T  T",    # row5: spring floor; spawn col0
	], {
		# Vertical double-spike walls (deadly from left/right). Edge index e sits
		# between column e and e+1. Rows below map to the user's side annotations:
		#   r1 (Row2): cols2-5 walled            -> edges {2,3,4}
		#   r2 (Row3): staggered, gap mid          -> edges {1,2,4,5}
		#   r3 (Row4): flanks, open middle         -> edges {0,1,5,6}
		#   r4 (Row5): only the two outer flanks   -> edges {0,6}
		"spike_walls": [
			[2,1],[3,1],[4,1],
			[1,2],[2,2],[4,2],[5,2],
			[0,3],[1,3],[5,3],[6,3],
			[0,4],[6,4],
		],
		# Bee patrols the outer rectangle at double speed, ping-ponging.
		"bees": [bee_path([
			Vector2i(0, 0), Vector2i(7, 0), Vector2i(7, 5),
			Vector2i(0, 5), Vector2i(0, 1),
		], 7.0)],
	})
