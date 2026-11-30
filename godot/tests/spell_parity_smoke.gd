extends SceneTree

## New spell parity smoke: six previously-unsupported spell cards.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _fresh(data: GameData) -> BattleEngine:
	var preset: Dictionary = DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 11)
	engine.state["player"]["hand"] = []
	engine.state["player"]["board"] = []
	engine.state["player"]["traps"] = []
	engine.state["player"]["grave"] = []
	engine.state["player"]["mana"] = 10
	engine.state["player"]["max_mana"] = 10
	engine.state["enemy"]["hand"] = []
	engine.state["enemy"]["board"] = []
	engine.state["enemy"]["traps"] = []
	return engine

func _run() -> void:
	var data: GameData = GameDataScript.load_default()

	var revive := _fresh(data)
	revive.state["player"]["grave"] = ["rong_tuan"]
	revive._resolve_spell("player", "v4_1_25")
	var revive_ok: bool = revive.state["player"]["board"].size() == 1 \
		and String(revive.state["player"]["board"][0]["card_id"]) == "rong_tuan" \
		and bool(revive.state["player"]["board"][0]["exhausted"])

	var blast := _fresh(data)
	blast.state["player"]["traps"] = [{"card_id": "xian_di", "set_turn": 0}]
	var enemy := blast._summon("enemy", "shi_ling", false)
	blast._resolve_spell("player", "v4_4_21")
	var blast_ok: bool = blast.state["player"]["traps"].is_empty() \
		and blast.state["player"]["grave"].has("xian_di") \
		and int(enemy["hp"]) == 1

	var hide := _fresh(data)
	hide.state["player"]["deck"] = ["v4_1_29"]
	hide.state["player"]["deck"].append("rong_tuan")
	hide._resolve_spell("player", "v4_4_23")
	var hide_ok: bool = hide.state["player"]["traps"].size() == 1

	var guide := _fresh(data)
	guide.state["player"]["deck"] = ["v4_1_11"]
	guide._resolve_spell("player", "huangquan_yindu")
	var guide_ok: bool = not guide._find_unit_by_card(guide.state["player"]["board"], "v4_1_11").is_empty() \
		and guide.state["player"]["deck"].is_empty()

	var lord := _fresh(data)
	lord.state["player"]["hand"] = ["shi_ling"]
	lord._resolve_spell("player", "shanzhu_ling")
	var lord_ok: bool = lord.state["player"]["hand"].is_empty() \
		and lord.state["player"]["board"].size() == 1 \
		and String(lord.state["player"]["board"][0]["card_id"]) == "shi_ling"

	var thunder := _fresh(data)
	thunder.state["player"]["deck"] = ["si_lei"]
	thunder._resolve_spell("player", "leifu_yinbing")
	var thunder_ok: bool = thunder.state["player"]["board"].size() == 1 \
		and Array(thunder.state["player"]["board"][0].get("keywords", [])).has("rush")

	var minghe := _fresh(data)
	minghe.state["player"]["deck"] = ["rong_tuan", "shi_ling"]
	minghe._resolve_spell("player", "minghe_huming")
	var minghe_ok: bool = int(minghe.state["player"]["armor"]) == 4

	print("SPELLPARITY revive=%s blast=%s hide=%s guide=%s lord=%s thunder=%s minghe=%s" % [
		str(revive_ok), str(blast_ok), str(hide_ok), str(guide_ok),
		str(lord_ok), str(thunder_ok), str(minghe_ok),
	])
	quit(0 if revive_ok and blast_ok and hide_ok and guide_ok and lord_ok and thunder_ok and minghe_ok else 1)
