extends SceneTree

func _init() -> void:
	_capture.call_deferred()

func _snap(path: String) -> void:
	for _i in range(15):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height())

func _capture() -> void:
	var home_script := load("res://scripts/ui/home_screen.gd")
	var home = home_script.new()
	get_root().add_child(home)
	await _snap("/tmp/v46-home.png")
	home.queue_free()
	await process_frame
	var battle_script := load("res://scripts/ui/battle_screen.gd")
	var battle = battle_script.new()
	get_root().add_child(battle)
	await _snap("/tmp/v46-battle.png")
	quit()
