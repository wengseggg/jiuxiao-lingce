class_name DeckRules
extends RefCounted

## One faction + neutral + the hero's own signature cards.
## The chosen faction may be any non-neutral faction; it does not have to be
## the hero's faction. Signature cards are the only cross-faction exception.

const DECK_SIZE := 30
const EXTRA_MAX := 10
const NEUTRAL := "中立"

var data: GameData

func _init(game_data: GameData) -> void:
	data = game_data

func available_factions() -> Array:
	return data.faction_list()

func hero(hero_id: String) -> Dictionary:
	return data.hero(hero_id)

func card(card_id: String) -> Dictionary:
	return data.card(card_id)

func is_signature(card_data: Dictionary, hero_id: String) -> bool:
	return String(card_data.get("signatureOwner", "")) == hero_id

func is_neutral(card_data: Dictionary) -> bool:
	return String(card_data.get("faction", NEUTRAL)) == NEUTRAL

func max_copies(card_data: Dictionary, hero_id: String) -> int:
	var explicit := int(card_data.get("maxCopies", 0))
	if explicit > 0:
		return explicit
	return 1 if is_signature(card_data, hero_id) else 2

func legal_for_faction(card_data: Dictionary, hero_id: String, faction: String) -> bool:
	if card_data.is_empty():
		return false
	if bool(card_data.get("token", false)):
		return false
	var owner := String(card_data.get("signatureOwner", ""))
	if owner != "" and owner != hero_id:
		return false
	if owner == hero_id:
		return true
	return is_neutral(card_data) or String(card_data.get("faction", "")) == faction

func card_legality_error(card_data: Dictionary, hero_id: String, faction: String, in_extra: bool = false) -> String:
	if card_data.is_empty():
		return "未知卡牌。"
	if bool(card_data.get("token", false)):
		return "衍生物不能放入卡组。"
	if in_extra and not bool(card_data.get("extra", false)):
		return "主卡组卡牌不能放入额外卡区。"
	if not in_extra and bool(card_data.get("extra", false)):
		return "秘境/英灵卡必须放入额外卡区。"
	var owner := String(card_data.get("signatureOwner", ""))
	if owner != "" and owner != hero_id:
		return "不能携带其他角色的本命牌「%s」。" % String(card_data.get("name", ""))
	if owner == "" and not is_neutral(card_data) and String(card_data.get("faction", "")) != faction:
		return "「%s」属于%s，超出本卡组选择的%s。" % [
			String(card_data.get("name", "")),
			String(card_data.get("faction", "")),
			faction,
		]
	return ""

func validate(deck: Array, extra: Array, hero_id: String, faction: String) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	var hero_data := data.hero(hero_id)
	if hero_data.is_empty():
		errors.append("未知角色。")
	if faction == "" or faction == NEUTRAL:
		errors.append("请选择一个非中立门派。")
	elif not available_factions().has(faction):
		errors.append("未知门派：%s。" % faction)
	if deck.size() != DECK_SIZE:
		errors.append("主卡组需要正好 %d 张，当前 %d 张。" % [DECK_SIZE, deck.size()])
	if extra.size() > EXTRA_MAX:
		errors.append("额外卡区最多 %d 张，当前 %d 张。" % [EXTRA_MAX, extra.size()])

	var counts: Dictionary = {}
	for card_id_value in deck:
		var card_id := String(card_id_value)
		var card_data := data.card(card_id)
		if card_data.is_empty():
			errors.append("未知卡牌：%s。" % card_id)
			continue
		if bool(card_data.get("extra", false)):
			errors.append("「%s」是额外卡，不能放入主卡组。" % String(card_data.get("name", card_id)))
		var reason := card_legality_error(card_data, hero_id, faction, false)
		if reason != "":
			errors.append(reason)
		counts[card_id] = int(counts.get(card_id, 0)) + 1

	for card_id in counts.keys():
		var card_data := data.card(String(card_id))
		var limit := max_copies(card_data, hero_id)
		if int(counts[card_id]) > limit:
			errors.append("「%s」最多 %d 张，当前 %d 张。" % [
				String(card_data.get("name", card_id)), limit, int(counts[card_id]),
			])

	var extra_counts: Dictionary = {}
	for card_id_value in extra:
		var card_id := String(card_id_value)
		var card_data := data.card(card_id)
		if card_data.is_empty():
			errors.append("未知额外卡牌：%s。" % card_id)
			continue
		if not bool(card_data.get("extra", false)):
			errors.append("「%s」不是额外卡。" % String(card_data.get("name", card_id)))
		var reason := card_legality_error(card_data, hero_id, faction, true)
		if reason != "":
			errors.append(reason)
		extra_counts[card_id] = int(extra_counts.get(card_id, 0)) + 1

	for card_id in extra_counts.keys():
		var card_data := data.card(String(card_id))
		var limit := max_copies(card_data, hero_id)
		if int(extra_counts[card_id]) > limit:
			errors.append("额外卡「%s」最多 %d 张。" % [String(card_data.get("name", card_id)), limit])

	# Small quality warning, not a hard rule.
	if deck.size() == DECK_SIZE:
		var monsters := 0
		for card_id in deck:
			if String(data.card(String(card_id)).get("type", "")) == "monster":
				monsters += 1
		if monsters < 12:
			warnings.append("灵兽只有 %d 张，可能缺少站场手段。" % monsters)

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"counts": counts,
		"extra_counts": extra_counts,
		"size": deck.size(),
		"extra_size": extra.size(),
	}

func available_pool(hero_id: String, faction: String, include_extra: bool = false) -> Array:
	var out: Array = []
	for card_data in data.cards.values():
		if bool(card_data.get("token", false)):
			continue
		if bool(card_data.get("extra", false)) != include_extra:
			continue
		if not legal_for_faction(card_data, hero_id, faction):
			continue
		out.append(card_data)
	out.sort_custom(func(a, b):
		var ac := int(a.get("cost", 0))
		var bc := int(b.get("cost", 0))
		if ac != bc:
			return ac < bc
		return String(a.get("name", "")) < String(b.get("name", ""))
	)
	return out

func preset_for(hero_id: String, faction: String) -> Dictionary:
	for preset_data in data.presets:
		if String(preset_data.get("hero", "")) == hero_id and String(preset_data.get("faction", "")) == faction:
			return preset_data
	return {}
