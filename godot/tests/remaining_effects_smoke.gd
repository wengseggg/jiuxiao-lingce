extends SceneTree

## Remaining effect batch: field cost/activations, reactive trap set, and the
## last monster/spell handlers.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _fresh(data: GameData) -> BattleEngine:
	var preset: Dictionary = DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 17)
	for side in ["player", "enemy"]:
		engine.state[side]["hand"] = []
		engine.state[side]["board"] = []
		engine.state[side]["traps"] = []
		engine.state[side]["grave"] = []
		engine.state[side]["mana"] = 10
		engine.state[side]["max_mana"] = 10
	return engine

func _run() -> void:
	var data: GameData = GameDataScript.load_default()

	var sink := _fresh(data)
	sink.state["player"]["traps"] = [{"card_id": "xian_di", "set_turn": 0}]
	sink._summon("enemy", "bai_chi", false)
	var sink_ok: bool = sink.state["enemy"]["board"].is_empty() \
		and sink.state["enemy"]["hand"].has("bai_chi") \
		and sink.state["player"]["traps"].is_empty()

	var burial := _fresh(data)
	burial.state["player"]["grave"] = ["rong_tuan", "shi_ling", "guanxing", "bai_du"]
	burial.state["player"]["traps"] = [{"card_id": "mingtu_zangzhen", "set_turn": 0}]
	burial._summon("enemy", "shi_ling", false)
	var burial_ok: bool = burial.state["enemy"]["board"].is_empty() \
		and burial.state["player"]["grave"].has("shi_ling")

	var counter := _fresh(data)
	counter.state["player"]["traps"] = [{"card_id": "tian_fa", "set_turn": 0}]
	counter.state["enemy"]["hand"] = ["v4_0_19"]
	counter.state["turn"] = "enemy"
	counter.play_card("enemy", 0)
	var counter_ok: bool = counter.state["player"]["traps"].is_empty() \
		and int(counter.state["enemy"]["hp"]) == 28 \
		and not counter.state["player"]["hand"].is_empty()

	var forest := _fresh(data)
	for i in range(3):
		forest._summon_shan_token("player", false)
	forest.state["player"]["traps"] = [{"card_id": "xianlin_zhen", "set_turn": 0}]
	var attacker := forest._summon("enemy", "bai_chi", false)
	forest.state["turn"] = "enemy"
	forest.attack("enemy", int(attacker["uid"]), "hero")
	var forest_ok: bool = int(forest.state["player"]["hp"]) == 30 \
		and forest.state["player"]["traps"].is_empty()

	var field := _fresh(data)
	field.state["player"]["field"] = {"card_id": "zhoutian", "used_turn": -1}
	field.state["player"]["deck"] = ["v4_0_19"]
	var field_cost_ok: bool = field.cost_of("player", "v4_0_19") == 0
	var field_used_ok: bool = field.use_field_activated("player")
	var field_once_ok: bool = not field.use_field_activated("player")
	var field_ok: bool = field_cost_ok and field_used_ok and field_once_ok

	var ember := _fresh(data)
	ember.state["player"]["grave"] = ["rong_tuan", "shi_ling", "guanxing", "bai_du", "v4_1_11"]
	ember._summon("player", "huangquan_di", true)
	var ember_ok: bool = not ember._find_unit_by_card(ember.state["player"]["board"], "huangquan_di").is_empty() \
		and ember.state["player"]["board"].size() >= 2

	var ghost_king := _fresh(data)
	ghost_king._summon("player", "baigui_wang", true)
	var ghost_king_ok: bool = ghost_king.state["player"]["board"].size() >= 3 \
		and int(ghost_king.state["player"]["board"][0].get("atk", 0)) >= 10

	var rewind := _fresh(data)
	var unit := rewind._summon("player", "rong_tuan", false)
	rewind.state["turn_start_boards"] = {"player": [], "enemy": []}
	rewind._resolve_spell("player", "shiguang_huisuo")
	var rewind_ok: bool = rewind.state["player"]["board"].is_empty()
	rewind.end_turn("player")
	rewind_ok = rewind_ok and rewind._find_unit_by_card(rewind.state["player"]["board"], "rong_tuan").is_empty() == false

	print("REMAINING sink=%s burial=%s counter=%s forest=%s field=%s ember=%s ghostking=%s rewind=%s" % [
		str(sink_ok), str(burial_ok), str(counter_ok), str(forest_ok),
		str(field_ok), str(ember_ok), str(ghost_king_ok), str(rewind_ok),
	])
	quit(0 if sink_ok and burial_ok and counter_ok and forest_ok and field_ok and ember_ok and ghost_king_ok and rewind_ok else 1)
