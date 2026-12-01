extends SceneTree

## Gallery smoke: all cards render, filters work, the unified layout has a real
## backdrop / no out-of-bounds controls / no big black frame, CardView exposes
## cost/name/type/atk-hp/「详」with a non-overlapping faction badge, and the card
## detail layer opens and closes.

const LayoutChecks := preload("res://tests/ui_layout_checks.gd")
const CardViewScript := preload("res://scripts/ui/card_view.gd")

const VIEW := Vector2(1280, 720)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var data: GameData = GameData.load_default()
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
	screen.search_edit.text = ""
	screen.type_filter.select(0)
	screen._refresh()
	await process_frame
	var filter_ok: bool = all_cards == 249 and monsters > 0 and monsters < all_cards and searched > 0

	# 统一布局：铺满底图、无越界、无大黑框、标题与筛选控件存在。
	var bounds := LayoutChecks.out_of_bounds(screen, VIEW)
	var blacks := LayoutChecks.opaque_black_blocks(screen, VIEW)
	var layout_ok: bool = LayoutChecks.has_full_backdrop(screen, VIEW) \
		and bounds.is_empty() and blacks.is_empty() \
		and LayoutChecks.find_label(screen, "卡牌图鉴") != null \
		and screen.search_edit != null and screen.type_filter != null \
		and screen.faction_filter != null and screen.cost_filter != null \
		and screen.grid.columns == 6 \
		and LayoutChecks.has_scroll(screen)

	# 卡面字段：费用 / 名称 / 类型 / 攻命 / 「详」/ 门派徽记不遮字。
	var monster_id := ""
	for key in data.cards:
		if String(data.card(String(key)).get("type", "")) == "monster":
			monster_id = String(key)
			break
	var probe = CardViewScript.new()
	probe.setup(monster_id, data.card(monster_id), null, Vector2(175, 185), true)
	screen.add_child(probe)
	await process_frame
	await process_frame
	var report: Dictionary = LayoutChecks.card_view_report(probe, data.card(monster_id))
	var card_ok: bool = bool(report["name"]) and bool(report["cost"]) and bool(report["type"]) and bool(report["type_absent"]) and bool(report["race"]) and bool(report["stats_sym"]) \
		and bool(report["stats"]) and bool(report["detail"]) \
		and bool(report["badge"]) and bool(report["badge_clear"])
	var grid_card_ok: bool = screen.grid.get_child_count() > 0 \
		and LayoutChecks.find_button(screen.grid.get_child(0), "详") != null
	probe.queue_free()
	await process_frame

	# 详情层：能打开、标题/内容/关闭按钮齐全、关闭按钮生效、面板不越界。
	screen._show_detail(monster_id)
	await process_frame
	await process_frame
	var monster_name := String(data.card(monster_id).get("name", monster_id))
	var detail_open: bool = screen.detail_layer != null and screen.detail_layer.visible \
		and LayoutChecks.find_label_containing(screen.detail_layer, monster_name) != null
	var close_button := LayoutChecks.find_button_containing(screen.detail_layer, "关闭")
	var detail_bounds := LayoutChecks.out_of_bounds(screen.detail_layer, VIEW)
	var detail_ok: bool = detail_open and close_button != null and detail_bounds.is_empty() \
		and screen.close_overlay() and not screen.detail_layer.visible
	screen._show_detail(monster_id)
	await process_frame
	await process_frame
	var top_close := LayoutChecks.find_button_containing(screen.detail_layer, "× 关闭")
	detail_ok = detail_ok and top_close != null
	if top_close != null:
		top_close.emit_signal("pressed")
		await process_frame
		detail_ok = detail_ok and not screen.detail_layer.visible

	print("GALLERY all=%d monsters=%d searched=%d layout=%s card=%s grid_card=%s detail=%s bounds=%s blacks=%s" % [
		all_cards, monsters, searched, str(layout_ok), str(card_ok), str(grid_card_ok),
		str(detail_ok), str(bounds), str(blacks),
	])
	screen.queue_free()
	quit(0 if filter_ok and layout_ok and card_ok and grid_card_ok and detail_ok else 1)
