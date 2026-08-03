extends Node
## Global constants — autoloaded as "C".
## Faithful port of src/engine/constants.ts.

# --- Resolution scale ---
# Internal render resolution multiplier. All pixel sizes derive from this so the
# whole game scales as one unit while keeping identical proportions. Raising RES
# gives sprites more pixels to draw into (crisper dogs/sunflower) since the source
# art is high-res (~70px dogs, ~140px sunflower) being downscaled to fit a cell.
const RES := 4

# --- Layout: fixed 8 cols x 6 rows of cells ---
# Cells are SQUARE and 3x the ball's size (ball diameter = CELL / 3).
const COLS := 8
const ROWS := 6
const CELL_W := 48 * RES   # 48 @ RES1 ... 192 @ RES4
const CELL_H := 48 * RES

const TOP_HUD := 16 * RES
const BOT_HUD := 24 * RES

# Viewport derived from the grid so cells are exactly CELL px square.
const VIEW_W := COLS * CELL_W
const VIEW_H := TOP_HUD + ROWS * CELL_H + BOT_HUD
# Playable area: y in [TOP_HUD, TOP_HUD + ROWS*CELL_H)

# Platform geometry: tiles span 80% of the cell width with a 10% gap each side.
const TILE_INSET_FRAC := 0.10
const PLAT_H := 12.0 * RES   # platform thickness (px)
const LINE_W := float(RES)   # base stroke width for grid/wall outlines

# --- Bounce cadences (seconds; TS used milliseconds) ---
# SPEED_SCALE multiplies every movement DURATION. Lower speed = longer durations,
# so 0.8x speed = 1/0.8 = 1.25x time. Bump this to slow the whole game down.
const SPEED_SCALE := 1.25
const BOUNCE_S := 0.360 * SPEED_SCALE   # one full bounce in place
const HOP_S := 0.240 * SPEED_SCALE      # one full bounce that lands one cell sideways
const JUMP_RISE_S := 0.200 * SPEED_SCALE # time to ascend one row
const FALL_S := 0.240 * SPEED_SCALE     # time to descend one row
const GLIDE_S := 0.150 * SPEED_SCALE    # time to slide one cell across ice (faster than a hop)
# Teleport: brief hold at the source (absorb) then at the destination (emerge)
# so the player can see where they went before being launched.
const TELEPORT_IN_S := 0.30   # absorb pause at the source portal
const TELEPORT_OUT_S := 0.35  # emerge pause at the destination before launch

# --- Bumpy visuals ---
# Ball is 1/3 of a cell: diameter = CELL_W/3 -> radius CELL_W/6.
const BUMPY_RADIUS := CELL_W / 6.0
const BOUNCE_HEIGHT := 14.0 * RES     # px above platform at bounce apex
const FRUIT_RADIUS := BUMPY_RADIUS    # fruits ~= ball size

# --- Floor kinds (string enum, mirrors FloorKind) ---
const RED := "red"
const ICE := "ice"
const BUMPER := "bumper"
const SPIKE := "spike"              # spikes on TOP only: deadly to land on; solid bonk from below
const SPIKE_DOWN := "spike_down"    # spikes on BOTTOM only: safe to land on top; deadly hit from below
const SPIKE_UPDOWN := "spike_updown" # spikes top AND bottom: deadly landing on OR hitting from below
const CLOUD := "cloud"
const GREEN := "green"
const BRICK := "brick"
const TRAMPOLINE := "trampoline"   # landing on it AUTO-launches Bumpy upward (no jump press)
const WOOD := "wood"               # dissolving: supports ONE bounce, then breaks as Bumpy leaves
const ARROW_UP := "arrow_up"
const ARROW_DOWN := "arrow_down"
const ARROW_LEFT := "arrow_left"
const ARROW_RIGHT := "arrow_right"
const HONEY := "honey"
# Shortening tile: 3 lengths (normal->mid->short), each bounce shrinks it, then
# it vanishes. Like GREEN but 3 discrete steps. floorDurability 3->2->1->0(gone).
const SHRINK := "shrink"
const SHRINK_DURABILITY := 3
# Teleport tile: falling onto it absorbs Bumpy and LAUNCHES him upward from the
# NEXT teleport tile in reading order (left->right, top->bottom), wrapping around.
const TELEPORT := "teleport"
# Side-bounce ledges: landing forces a hop in the slope direction.
const SIDE_L := "side_l"     # slope falls right->left: bounces you 1 cell LEFT
const SIDE_R := "side_r"     # slope falls left->right: bounces you 1 cell RIGHT
const DSIDE_L := "dside_l"   # double: bounces 2 cells LEFT
const DSIDE_R := "dside_r"   # double: bounces 2 cells RIGHT
# Directional floor gates (horizontal tiles):
const GATE_UP := "gate_up"       # pass through from BELOW (up); solid from above (bounce)
const GATE_DOWN := "gate_down"   # stand on top; press Down to pass through downward

# --- Wall kinds (vertical edges between cells) ---
const WALL_SOLID := "solid"   # blocks horizontal movement
const WALL_GATE := "gate"     # toggles open/closed
const WALL_SPIKE := "spike"   # blocks movement AND kills if you move into it
const WALL_GATE_LR := "gate_lr"  # directional: only crossable left->right
const WALL_GATE_RL := "gate_rl"  # directional: only crossable right->left

# --- Side-move arc ---
const HOP_APEX := CELL_H * 0.55   # peak lift of a sideways arc (parabola height)

const GREEN_DURABILITY := 4

# --- Palette (ported from PALETTE in constants.ts) ---
const PALETTE := {
	"bg": Color("0a0a3a"),
	"bg_stripe_a": Color("1a1052"),
	"bg_stripe_b": Color("2c1a6e"),
	"curtain_red": Color("e84050"),
	"curtain_red_dark": Color("a02030"),

	"decor": Color("241f5a"),
	"decor_dark": Color("181440"),
	"star": Color("3a3a8e"),
	"star_bright": Color("7a7ade"),

	"red": Color("d62848"),
	"red_top": Color("ff7a90"),
	"red_under": Color("5a1024"),

	"ice": Color("5cc8ff"),
	"ice_top": Color("c8eaff"),
	"ice_under": Color("1a4a7a"),

	"bumper": Color("ff9020"),
	"bumper_top": Color("ffd060"),
	"bumper_under": Color("7a3a08"),

	"spike": Color("ff5030"),
	"spike_top": Color("ffa830"),
	"spike_under": Color("9a1010"),

	"cloud": Color("e8e8ff"),
	"cloud_top": Color("ffffff"),
	"cloud_under": Color("a0a0d0"),

	"green": Color("3aae3a"),
	"green_top": Color("90e890"),
	"green_under": Color("1a5a1a"),

	"brick": Color("a04020"),
	"brick_mortar": Color("601020"),
	"brick_top": Color("d06040"),

	"tramp": Color("2c8a4a"),
	"tramp_top": Color("60e890"),
	"tramp_under": Color("104a24"),
	"tramp_spring": Color("c0c0d0"),

	"wood": Color("b07838"),
	"wood_top": Color("e0b070"),
	"wood_under": Color("6a4818"),
	"wood_grain": Color("8a5a28"),

	"arrow": Color("9a5ad6"),
	"arrow_top": Color("d8a8ff"),
	"arrow_glyph": Color("ffffff"),

	"honey": Color("d8a020"),
	"honey_top": Color("ffe070"),
	"honey_under": Color("7a5a00"),

	"wall": Color("a04020"),
	"wall_top": Color("d06040"),
	"gate_open": Color(0.604, 0.353, 0.839, 0.3),
	"gate_closed": Color("9a5ad6"),

	"bumpy_face": Color("ff8038"),
	"bumpy_face_light": Color("ffb878"),
	"bumpy_face_shadow": Color("9a4218"),
	"bumpy_features": Color("1a0a0a"),
	"bumpy_eye": Color("fff0e0"),
	"bumpy_dying": Color("ff2030"),

	"fruit_red": Color("e63040"),
	"fruit_pink": Color("ff7080"),
	"fruit_yellow": Color("fff088"),
	"fruit_green": Color("3aae3a"),
	"fruit_orange": Color("ff9020"),
	"fruit_brown": Color("a04020"),
	"fruit_white": Color("ffe0d8"),

	"exit_outer": Color("ff9020"),
	"exit_mid": Color("ff5030"),
	"exit_inner": Color("fff088"),

	"text": Color("ffe8c8"),
	"text_dim": Color("7060a0"),
	"text_accent": Color("ff7a90"),
	"hud_bar": Color("5a1024"),
	"hud_bar_top": Color("d62848"),
}

func cell_left(c: int) -> float:
	return float(c * CELL_W)

func cell_top(r: int) -> float:
	return float(TOP_HUD + r * CELL_H)

func cell_center_x(c: int) -> float:
	return cell_left(c) + CELL_W / 2.0

# Y of the platform's TOP surface within cell (c,r).
func platform_top_y(r: int) -> float:
	return cell_top(r) + CELL_H - PLAT_H

# Ball CENTER Y when resting on the platform of cell r (sits ON it, not in it).
func rest_center_y(r: int) -> float:
	return platform_top_y(r) - BUMPY_RADIUS

# Ball CENTER Y at the vertical middle of cell r — used for sideways travel so
# Bumpy passes through open air, not skimming/clipping the platform surface.
func mid_center_y(r: int) -> float:
	return cell_top(r) + CELL_H / 2.0
