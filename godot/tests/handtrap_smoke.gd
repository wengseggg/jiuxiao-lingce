extends SceneTree

## Hand-trap smoke: the four exported hand traps must trigger from hand
## without being normal-played.

const GameDataScript := preload("res://scripts/core/game_data.gd")
const DeckRulesScript := preload("res://scripts/core/deck_rules.gd")
const BattleEngineScript := preload("res://scripts/core/battle_engine.gd")

func _init() -> void:
	_run.call_deferred()

func _fresh(data: GameData) -> BattleEngine:
	var preset: Dictionary = DeckRulesScript.new(data).preset_for("qinglan", "玄门")
	var engine: BattleEngine = BattleEngineScript.new(data)
	engine.start("qinglan", Array(preset["deck"]), "chixiao", Array(preset["deck"]), 7)
	engine.state["player"]["hand"] = []
	engine.state["player"]["board"] = []
	engine.state["enemy"]["hand"] = []
	engine.state["enemy"]["board"] = []
	engine.state["player"]["mana"] = 10
	engine.state["player"]["max_mana"] = 10
	return engine

func _run() -> void:
	var data: GameData = GameDataScript.load_default()

	var jie := _fresh(data)
	jie.state["player"]["hand"] = ["jielei"]
	var enemy_hp := int(jie.state["enemy"]["hp"])
	jie._summon("enemy", "v4_0_15", true)
	var jielei_ok: bool = jie.state["enemy"]["board"].is_empty() \
		and int(jie.state["enemy"]["hp"]) == enemy_hp - 1 \
		and jie.state["player"]["hand"].is_empty() \
		and jie.state["player"]["grave"].has("jielei")

	var wu := _fresh(data)
	var enemy_unit := wu._summon("enemy", "v4_0_15", false)
	wu.state["player"]["hand"] = ["wuyin"]
	wu.state["turn"] = "enemy"
	var player_hp := int(wu.state["player"]["hp"])
	wu.attack("enemy", int(enemy_unit["uid"]), "hero")
	var wuyin_ok: bool = int(wu.state["player"]["hp"]) == player_hp \
		and wu.state["player"]["hand"].is_empty() \
		and bool(enemy_unit.get("exhausted", false)) \
		and wu.state["player"]["grave"].has("wuyin")

	var hu := _fresh(data)
	var hu_unit := hu._summon("enemy", "bai_chi", false)
	hu.state["player"]["hand"] = ["v4_n_8"]
	hu.state["turn"] = "enemy"
	var hu_hp := int(hu.state["player"]["hp"])
	hu.attack("enemy", int(hu_unit["uid"]), "hero")
	var humai_ok: bool = int(hu.state["player"]["hp"]) == hu_hp \
		and not hu.state["player"]["hand"].has("v4_n_8") \
		and int(hu.state["enemy"]["hp"]) == 29

	var yue := _fresh(data)
	var yue_unit := yue._summon("enemy", "v4_0_15", false)
	yue.state["player"]["hand"] = ["v4_n_7"]
	yue.state["enemy"]["hp"] = 10
	yue.state["turn"] = "enemy"
	yue.attack("enemy", int(yue_unit["uid"]), "hero")
	var yueling_ok: bool = int(yue.state["enemy"]["hp"]) == 8 \
		and yue.state["player"]["hand"].is_empty() \
		and int(yue.state["player"]["hp"]) < 30

	print("HANDTRAP jielei=%s wuyin=%s humai=%s yueling=%s" % [
		str(jielei_ok), str(wuyin_ok), str(humai_ok), str(yueling_ok),
	])
	quit(0 if jielei_ok and wuyin_ok and humai_ok and yueling_ok else 1)
