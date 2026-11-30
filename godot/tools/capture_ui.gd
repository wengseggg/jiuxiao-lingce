extends SceneTree

func _init() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main := main_scene.instantiate()
	get_root().add_child(main)
	for _i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	img.save_png("/tmp/v45-home.png")
	print("HOME ", img.get_width(), "x", img.get_height())

	var BattleScript := load("res://scripts/ui/battle_screen.gd")
	var battle := BattleScript.new()
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_root().add_child(battle)
	for _i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	img = get_root().get_texture().get_image()
	img.save_png("/tmp/v45-battle.png")
	print("BATTLE ", img.get_width(), "x", img.get_height())
	quit()
