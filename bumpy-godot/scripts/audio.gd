extends Node
## Autoloaded as "Audio". Central sound bank + music player.
##
## Usage:
##   Audio.play("woof")            # one-shot SFX (dog-face pickup)
##   Audio.play("bounce", -6.0)    # quieter (dB offset)
##   Audio.play_music("intro_music")        # start/loop a track
##   Audio.stop_music()
##   Audio.toggle_music_muted()             # mute/unmute (bound to M key)
##
## SFX use a small pool of players so overlapping sounds don't cut each other
## off (Bumpy bounces constantly). Missing files are ignored gracefully.

const SFX_DIR := "res://assets/audio/"
const POOL_SIZE := 8

# Music tracks are MP3 (imported as AudioStreamMP3, which supports gapless
# looping via its own `loop` flag). Keyed by name -> res:// path.
const MUSIC_FILES := {
	"intro_music": "res://assets/audio/intro_music.mp3",
	"background_music": "res://assets/audio/background_music.mp3",
}
const MUSIC_DB := -10.0   # background music sits under the SFX

# Per-sound default volume trims (dB). Bounce/hop fire a lot -> keep them low.
const VOLUME_DB := {
	"bounce": -14.0,
	"hop": -10.0,
	"jump": -6.0,
	"woof": -2.0,
	"bump": -8.0,
	"brick": -6.0,
	"gate": -8.0,
	"trampoline": -4.0,
	"ice": -10.0,
	"honey": -6.0,
	"death": -3.0,
	"level_clear": -3.0,
	"win_fanfare": -2.0,
	"select": -5.0,
}

var _streams: Dictionary = {}          # name -> AudioStream
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer

func _ready() -> void:
	_preload_all()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	add_child(_music)
	_music.finished.connect(_on_music_finished)

func _preload_all() -> void:
	# Explicit list (not a directory scan): exported builds don't expose source
	# .wav files to DirAccess — only load() with the res:// path is remapped.
	# Keep this in sync with tools/synth.py's REGISTRY.
	var names := [
		"woof", "bounce", "hop", "jump", "bump", "brick", "gate",
		"trampoline", "ice", "honey", "death", "level_clear",
		"win_fanfare", "select", "music_title",
	]
	for name in names:
		var path: String = SFX_DIR + name + ".wav"
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream != null:
				_streams[name] = stream
		else:
			push_warning("Audio: missing %s" % path)
	# music tracks (mp3) — enable native looping on each
	for name in MUSIC_FILES:
		var path: String = MUSIC_FILES[name]
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStreamMP3:
				stream.loop = true   # gapless loop; play_music picks per-call
			if stream != null:
				_streams[name] = stream
		else:
			push_warning("Audio: missing %s" % path)

## Play a one-shot sound effect by name. Optional extra_db trims volume.
func play(name: String, extra_db := 0.0) -> void:
	var stream = _streams.get(name)
	if stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = float(VOLUME_DB.get(name, 0.0)) + extra_db
	p.play()

var _music_name := ""
var _music_loop := true
var _music_muted := false

## Start (or restart) a music track by name. `loop` keeps it repeating.
func play_music(name: String, loop := true, db := MUSIC_DB) -> void:
	var stream = _streams.get(name)
	if stream == null:
		return
	_music_name = name
	_music_loop = loop
	if stream is AudioStreamMP3:
		stream.loop = loop   # native gapless loop for mp3
	_music.stream = stream
	_music.volume_db = db
	_music.play()
	_music.stream_paused = _music_muted   # if muted, start paused (silent)

func stop_music() -> void:
	_music_name = ""
	_music.stop()

## Mute/unmute the background music. Returns the new muted state.
## The track keeps its position (paused), so unmuting resumes where it was.
func toggle_music_muted() -> bool:
	_music_muted = not _music_muted
	_music.stream_paused = _music_muted
	return _music_muted

func is_music_muted() -> bool:
	return _music_muted

func _on_music_finished() -> void:
	# Fallback manual loop (covers non-mp3 streams / any that lack a loop flag).
	if _music_loop and _music_name != "" and _music.stream != null:
		_music.play()
