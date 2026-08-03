extends Node2D
## Main game controller + top-level game state machine.
## States: START (title screen) -> PLAYING (campaign) -> WON (end screen).
## Owns the World, WorldView, Player, HUD, and the Screens overlay.

@onready var world_view: WorldView = $WorldView
@onready var player: Player = $Player
@onready var hud: CanvasLayer = $HUD
@onready var start_screen: Control = $Screens/StartScreen
@onready var win_screen: Control = $Screens/WinScreen

enum State { START, PLAYING, WON }
var state: int = State.START

# Display titles shown in the HUD, by play position (index). Purely cosmetic —
# the internal level names (world.level.name) are unchanged.
const LEVEL_TITLES := [
	"AITONA", "EL CAPRICHO", "YOGA WITH GIANNI", "TOSSA DE MAR",
	"FANTASTIC RACE", "SUDAFRICA SAFARI", "RELAXING MATCHA", "JAPAN",
]

var campaign: Array = []
var level_index := 0
var world: World
var moves := 0
var win_timer := 0.0
var bees: Array = []          # active Bee nodes for the current level
var _web_audio_unlocked := false

func _ready() -> void:
	campaign = Levels.campaign()
	_enter_start()

func _input(event: InputEvent) -> void:
	if state == State.START and OS.has_feature("web") and not _web_audio_unlocked:
		if _is_web_audio_gesture(event):
			_web_audio_unlocked = true
			Audio.play_music("intro_music")

# Window controls: Esc quits, F11 toggles fullscreen <-> windowed so the player
# is never trapped in fullscreen (important on macOS).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if not OS.has_feature("web"):
				get_tree().quit()
		elif event.keycode == KEY_R and state == State.PLAYING:
			# Restart the current level (handy when stuck).
			_load_level(level_index)
		elif event.keycode == KEY_M:
			# Toggle background/intro music on/off (in case it gets tiring).
			Audio.toggle_music_muted()
			if state == State.PLAYING:
				_update_hud()  # refresh the HUD mute hint
		elif event.keycode == KEY_F11 and not OS.has_feature("web"):
			var win := get_window()
			if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
				win.mode = Window.MODE_WINDOWED
			else:
				win.mode = Window.MODE_FULLSCREEN

# ----- state transitions -----
func _enter_start() -> void:
	state = State.START
	start_screen.visible = true
	win_screen.visible = false
	hud.visible = false
	# Browsers block autoplay until a user gesture, so only desktop starts the
	# title music automatically. On web, the first click/key/touch on the title
	# screen unlocks audio and starts the intro track.
	if not OS.has_feature("web") or _web_audio_unlocked:
		Audio.play_music("intro_music")
	# load level 0 underneath so the world exists, but it won't tick until PLAYING
	_load_level(0)

func _start_game() -> void:
	state = State.PLAYING
	start_screen.visible = false
	win_screen.visible = false
	hud.visible = true
	Audio.play_music("background_music")   # gameplay loop (loops until stopped)
	_load_level(0)

func _enter_won() -> void:
	state = State.WON
	win_screen.visible = true
	hud.visible = false
	Audio.stop_music()
	Audio.play("win_fanfare")

func _load_level(idx: int) -> void:
	level_index = idx
	world = World.new(campaign[idx])
	world_view.setup(world)
	player.setup(world)
	moves = 0
	win_timer = 0.0
	_spawn_bees()

func _spawn_bees() -> void:
	# clear any bees from the previous level
	for b in bees:
		if is_instance_valid(b):
			b.queue_free()
	bees.clear()
	# spawn from the level's bee definitions (drawn above WorldView, below HUD)
	for def in world.bees():
		var bee := Bee.new()
		add_child(bee)
		bee.setup(def, world)
		bees.append(bee)

# ----- main loop -----
func _process(dt: float) -> void:
	match state:
		State.START:
			if Input.is_action_just_pressed("ui_start"):
				Audio.play("select")
				_start_game()
		State.PLAYING:
			_tick_playing(dt)
		State.WON:
			pass  # end screen; nothing to update

func _tick_playing(dt: float) -> void:
	# count moves on fresh presses
	if Input.is_action_just_pressed("bumpy_left") \
			or Input.is_action_just_pressed("bumpy_right") \
			or Input.is_action_just_pressed("bumpy_jump"):
		moves += 1

	player.tick(dt)
	world.advance_pulses(dt)   # decay tile-animation timers (gates/springs/bumpers)

	# move enemies and check contact with the sunflower (lethal, like spikes)
	var vp := player.visual_pos()
	var sun := Vector2(vp["x"], vp["y"])
	for bee in bees:
		bee.tick(dt)
		if not player.is_dead() and not player.has_won() and bee.hits(sun):
			player.kill()

	# death -> restart the current level after the animation
	if player.is_dead() and player.phase["t"] > 0.9:
		_load_level(level_index)
		return

	# win -> brief "LEVEL CLEAR" pause, then advance (or end the game)
	if player.has_won():
		win_timer += dt
		if win_timer > 1.2:
			if level_index + 1 < campaign.size():
				_load_level(level_index + 1)
			else:
				_enter_won()
				return

	_update_hud()

func _update_hud() -> void:
	var label: RichTextLabel = hud.get_node("Info")
	var music_hint := "[M] MUSIC OFF" if Audio.is_music_muted() else "[M] MUSIC"
	var title: String = LEVEL_TITLES[level_index] if level_index < LEVEL_TITLES.size() else world.level["name"]
	# Centered HUD: level+dogs, the TITLE in a highlight color, restart & music.
	label.text = "[center]LV %d/%d   REMAINING DOGS %d      [color=#ff5566]%s[/color]      [R] RESTART   %s[/center]" % [
		level_index + 1, campaign.size(), world.fruits_remaining,
		title, music_hint,
	]

	var banner: Label = hud.get_node("Banner")
	if player.has_won():
		banner.visible = true
		banner.text = "LEVEL CLEAR"
	else:
		banner.visible = false

func _is_web_audio_gesture(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventMouseButton:
		return event.pressed
	if event is InputEventScreenTouch:
		return event.pressed
	return false
