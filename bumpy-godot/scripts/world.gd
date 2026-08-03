extends RefCounted
class_name World
## Faithful port of src/engine/world.ts.
##
## Level model (8 cols x 6 rows). Adjacent cells SHARE edges:
## the right edge of (c,r) IS the left edge of (c+1,r).
##
## A Level is a Dictionary:
##   {
##     "id": int, "name": String, "cols": int, "rows": int,
##     "cells": Array[Dictionary] (length cols*rows, row-major),
##     "rightEdges": Array[Dictionary] (length (cols-1)*rows, row-major),
##   }
##
## A cell is: { "floor": String|null, "content": Dictionary|null,
##              "floorDurability": int (green), "floorBroken": bool (brick) }
## An edge is: { "wall": String|null, "gateOpen": bool }
## content kinds: { "kind": "fruit", "fruit": String } | { "kind": "spawn" } | { "kind": "exit" }

var level: Dictionary
var fruits_remaining := 0
var exit_open := false
var exit_pos = null            # {c,r} or null
var spawn_pos := {"c": 0, "r": 0}

# --- View-only animation pulses (gameplay logic never reads these) ---
# The player marks a tile/edge as "just triggered"; WorldView decays the timer
# each frame and picks an animation frame from it. Keys:
#   floor pulse:  "c,r"          (springs, bumpers, floor gates)
#   edge pulse:   "e:c,r"        (vertical wall gates, between col c and c+1)
var _pulses: Dictionary = {}   # key -> seconds remaining
const PULSE_DUR := 0.28        # how long a trigger animation plays

func pulse_cell(c: int, r: int) -> void:
	_pulses["%d,%d" % [c, r]] = PULSE_DUR

func pulse_edge(c: int, r: int) -> void:
	_pulses["e:%d,%d" % [c, r]] = PULSE_DUR

# 0.0 (idle) .. 1.0 (just triggered). Returns 0 if no active pulse.
func cell_pulse(c: int, r: int) -> float:
	return _pulses.get("%d,%d" % [c, r], 0.0) / PULSE_DUR

func edge_pulse(c: int, r: int) -> float:
	return _pulses.get("e:%d,%d" % [c, r], 0.0) / PULSE_DUR

func advance_pulses(dt: float) -> void:
	for k in _pulses.keys():
		var t: float = _pulses[k] - dt
		if t <= 0.0:
			_pulses.erase(k)
		else:
			_pulses[k] = t

func _init(p_level: Dictionary) -> void:
	# Deep clone so resets restore the original layout.
	level = {
		"id": p_level.get("id", 0),
		"name": p_level.get("name", ""),
		"cols": p_level["cols"],
		"rows": p_level["rows"],
		"cells": p_level["cells"].map(func(c): return c.duplicate(true)),
		"rightEdges": p_level["rightEdges"].map(func(e): return e.duplicate(true)),
		# Optional enemy definitions. Each bee: {path:[Vector2i cells], speed, phase}
		# path points are CELL coords the bee flies between (looped).
		"bees": p_level.get("bees", []).map(func(bee): return bee.duplicate(true)),
	}
	_scan()

func bees() -> Array:
	return level.get("bees", [])

func _scan() -> void:
	fruits_remaining = 0
	exit_pos = null
	for r in range(level["rows"]):
		for c in range(level["cols"]):
			var cell := cell_at(c, r)
			var content = cell.get("content")
			if content != null:
				match content.get("kind"):
					"fruit":
						if not content.get("fake", false):
							fruits_remaining += 1   # fake fruits are cosmetic, never counted
					"spawn": spawn_pos = {"c": c, "r": r}
					"exit": exit_pos = {"c": c, "r": r}
	exit_open = fruits_remaining == 0

func in_bounds(c: int, r: int) -> bool:
	return c >= 0 and c < level["cols"] and r >= 0 and r < level["rows"]

func cell_at(c: int, r: int) -> Dictionary:
	if not in_bounds(c, r):
		return {"floor": null, "content": null}
	return level["cells"][r * level["cols"] + c]

func set_cell(c: int, r: int, cell: Dictionary) -> void:
	if not in_bounds(c, r):
		return
	level["cells"][r * level["cols"] + c] = cell

# Edge between (c,r) and (c+1,r). For c in [0, cols-2].
func right_edge_of(c: int, r: int) -> Dictionary:
	if c < 0 or c >= level["cols"] - 1 or r < 0 or r >= level["rows"]:
		return {"wall": C.WALL_SOLID}   # out-of-bounds = solid wall
	return level["rightEdges"][r * (level["cols"] - 1) + c]

func set_right_edge(c: int, r: int, e: Dictionary) -> void:
	if c < 0 or c >= level["cols"] - 1 or r < 0 or r >= level["rows"]:
		return
	level["rightEdges"][r * (level["cols"] - 1) + c] = e

# Edge between (c-1,r) and (c,r) — Bumpy's left edge.
func left_edge_of(c: int, r: int) -> Dictionary:
	return right_edge_of(c - 1, r)

# Can Bumpy traverse FROM (fromC,r) TO (toC,r) where toC = fromC +/- 1?
func can_cross_horizontal(from_c: int, to_c: int, r: int) -> bool:
	if not in_bounds(to_c, r):
		return false
	var edge := right_edge_of(from_c, r) if to_c > from_c else left_edge_of(from_c, r)
	var wall = edge.get("wall")
	if wall == null:
		return true
	if wall == C.WALL_GATE:
		return edge.get("gateOpen", false)
	# Directional gates: only crossable in the allowed direction.
	if wall == C.WALL_GATE_LR:
		return to_c > from_c   # only left -> right
	if wall == C.WALL_GATE_RL:
		return to_c < from_c   # only right -> left
	return false

func toggle_gate(from_c: int, to_c: int, r: int) -> void:
	var c: int = min(from_c, to_c)
	var e := right_edge_of(c, r)
	if e.get("wall") == C.WALL_GATE:
		set_right_edge(c, r, {"wall": C.WALL_GATE, "gateOpen": not e.get("gateOpen", false)})

# Effective floor of (c,r): null if no floor, or broken brick, or decayed green.
func effective_floor(c: int, r: int):
	var cell := cell_at(c, r)
	var f = cell.get("floor")
	if f == null:
		return null
	if (f == C.BRICK or f == C.WOOD) and cell.get("floorBroken", false):
		return null
	if f == C.GREEN and cell.get("floorDurability", 0) <= 0:
		return null
	if f == C.SHRINK and cell.get("floorDurability", 0) <= 0:
		return null
	return f

func hit_brick(c: int, r: int) -> void:
	var cell := cell_at(c, r)
	if cell.get("floor") == C.BRICK and not cell.get("floorBroken", false):
		var nc := cell.duplicate(true)
		nc["floorBroken"] = true
		set_cell(c, r, nc)

# Dissolving wood: breaks as Bumpy leaves it (after one supporting bounce).
func break_wood(c: int, r: int) -> void:
	var cell := cell_at(c, r)
	if cell.get("floor") == C.WOOD and not cell.get("floorBroken", false):
		var nc := cell.duplicate(true)
		nc["floorBroken"] = true
		set_cell(c, r, nc)

func decay_green(c: int, r: int) -> void:
	var cell := cell_at(c, r)
	if cell.get("floor") == C.GREEN:
		var d: int = cell.get("floorDurability", C.GREEN_DURABILITY) - 1
		var nc := cell.duplicate(true)
		nc["floorDurability"] = d
		set_cell(c, r, nc)

# Shortening tile: each bounce reduces its length; 0 = gone.
func decay_shrink(c: int, r: int) -> void:
	var cell := cell_at(c, r)
	if cell.get("floor") == C.SHRINK:
		var d: int = cell.get("floorDurability", C.SHRINK_DURABILITY) - 1
		var nc := cell.duplicate(true)
		nc["floorDurability"] = d
		set_cell(c, r, nc)

# All teleport tiles, in reading order (top->bottom, left->right).
func teleporters() -> Array:
	var out: Array = []
	for r in range(level["rows"]):
		for c in range(level["cols"]):
			if cell_at(c, r).get("floor") == C.TELEPORT:
				out.append(Vector2i(c, r))
	return out

# Given a teleporter cell, return the NEXT one in reading order (wraps around).
# Returns null if there are fewer than 2 teleporters.
func next_teleporter(c: int, r: int):
	var ts := teleporters()
	if ts.size() < 2:
		return null
	var here := Vector2i(c, r)
	var idx := ts.find(here)
	if idx == -1:
		return null
	return ts[(idx + 1) % ts.size()]

func collect_fruit(c: int, r: int) -> bool:
	var cell := cell_at(c, r)
	var content = cell.get("content")
	if content != null and content.get("kind") == "fruit":
		# Fake fruit: cosmetic decoy — leave it in place, never counts, no pickup.
		if content.get("fake", false):
			return false
		var nc := cell.duplicate(true)
		nc["content"] = null
		set_cell(c, r, nc)
		fruits_remaining -= 1
		if fruits_remaining <= 0:
			exit_open = true
		return true
	return false
