extends SceneTree

## Monster effect batch: battlecries, deathrattle, special summon, active skills
## and domain attack modifiers for previously-unhandled cards.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _fresh(data: GameData) -> BattleEngine:
	var preset: Dictionary = DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 13)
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

	var ju := _fresh(data)
	ju.state["player"]["grave"] = ["rong_tuan", "shi_ling", "guanxing"]
	ju._summon("player", "v4_1_11", true)
	var token := ju._find_unit_by_card(ju.state["player"]["board"], "spirit_token")
	var ju_ok: bool = not token.is_empty() and int(token["atk"]) == 2 and int(token["hp"]) == 2

	var bury := _fresh(data)
	bury.state["player"]["deck"] = ["gui_cha"]
	var buried := bury._summon("player", "v4_1_12", true)
	bury._destroy(buried)
	var bury_ok: bool = bury.state["player"]["hand"].has("gui_cha")

	var pick := _fresh(data)
	pick.state["player"]["hand"] = ["v4_1_18"]
	pick.state["player"]["grave"] = ["rong_tuan", "shi_ling", "guanxing"]
	var special_ok: bool = pick.can_special_summon("player", 0)

	var forest := _fresh(data)
	forest._summon("player", "shan_token", false)
	forest._summon("player", "v4_2_11", true)
	var forest_token := forest._find_unit_by_card(forest.state["player"]["board"], "shan_token")
	var forest_ok: bool = not forest_token.is_empty() and Array(forest_token.get("keywords", [])).has("guard")

	var search := _fresh(data)
	search.state["player"]["deck"] = ["shi_ling"]
	search._summon("player", "v4_2_16", true)
	var search_ok: bool = search.state["player"]["hand"].has("shi_ling")

	var trap_general := _fresh(data)
	trap_general.state["player"]["traps"] = [{"card_id": "xian_di", "set_turn": 0}, {"card_id": "v4_1_29", "set_turn": 0}]
	var general := trap_general._summon("player", "v4_4_01", true)
	var general_ok: bool = int(general["atk"]) == 6 and int(general["hp"]) == 8

	var thunder := _fresh(data)
	thunder.state["player"]["hand"] = ["si_lei"]
	var target := thunder._summon("enemy", "shi_ling", false)
	thunder._summon("player", "v4_4_02", true)
	var thunder_ok: bool = int(thunder.state["enemy"]["hp"]) == 28 and int(target["hp"]) <= 1

	var active := _fresh(data)
	active.state["player"]["grave"] = ["rong_tuan", "shi_ling"]
	var bone := active._summon("player", "hai_gu", true)
	var active_ok: bool = active.use_activated("player", int(bone["uid"])) \
		and int(bone["atk"]) == 3 and int(bone["hp"]) == 4

	var domain := _fresh(data)
	domain.state["player"]["traps"] = [{"card_id": "xian_di", "set_turn": 0}, {"card_id": "v4_1_29", "set_turn": 0}]
	var charged := domain._summon("player", "v4_4_13", true)
	var domain_ok: bool = domain.attack_value("player", charged) == 3

	print("MONSTER ju=%s bury=%s pick=%s forest=%s search=%s general=%s thunder=%s active=%s domain=%s" % [
		str(ju_ok), str(bury_ok), str(special_ok), str(forest_ok), str(search_ok),
		str(general_ok), str(thunder_ok), str(active_ok), str(domain_ok),
	])
	quit(0 if ju_ok and bury_ok and special_ok and forest_ok and search_ok and general_ok and thunder_ok and active_ok and domain_ok else 1)
