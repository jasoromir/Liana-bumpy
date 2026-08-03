extends Node
## Diagnostic: load Main, render a few frames, save a screenshot, quit.
## Run:  godot res://scenes/Shot.tscn  (non-headless; window flashes briefly)

func _ready() -> void:
	var main: PackedScene = load("res://scenes/Main.tscn")
	add_child(main.instantiate())
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://_diag_shot.png")
	print("SHOT SAVED")
	get_tree().quit()
