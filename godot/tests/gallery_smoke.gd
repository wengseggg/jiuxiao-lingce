extends SceneTree

## Gallery smoke: all cards render, and the new type/search filters execute.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var screen = preload("res://scripts/ui/gallery_screen.gd").new()
	get_root().add_child(screen)
	await process_frame
	await process_frame
	var all_cards: int = screen.grid.get_child_count()
	screen.type_filter.select(1) # 灵兽
	screen._refresh()
	await process_frame
	var monsters: int = screen.grid.get_child_count()
	screen.search_edit.text = "观星"
	screen._refresh()
	await process_frame
	var searched: int = screen.grid.get_child_count()
	var ok: bool = all_cards == 249 and monsters > 0 and monsters < all_cards and searched > 0
	print("GALLERY all=%d monsters=%d searched=%d" % [all_cards, monsters, searched])
	screen.queue_free()
	quit(0 if ok else 1)
