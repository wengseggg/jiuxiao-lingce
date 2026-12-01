class_name GameData
extends RefCounted

## Loads the exported web data once per screen/session.
## No Node dependency: safe to use from headless tests.

const DATA_DIR := "res://data"

var cards: Dictionary = {}          # id -> card dictionary
var heroes: Array = []              # hero dictionaries
var presets: Array = []             # legal single-faction presets
var trials: Array = []              # trial definitions
var factions: Dictionary = {}       # faction -> presentation info

const FACTION_DISPLAY := {
	"玄门": "玄门",
	"四海": "四海",
	"山精": "沧澜山",
	"九幽": "九幽谷",
	"雷部": "紫霄阁",
	"中立": "中立",
}

func faction_name(faction_key: String) -> String:
	return String(FACTION_DISPLAY.get(faction_key, faction_key))
var art: Dictionary = {}            # card id -> res:// path

static func load_default() -> GameData:
	var data := GameData.new()
	data._read_all()
	return data

func _read_json(file_name: String) -> Variant:
	var path := DATA_DIR.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open data file: %s" % path)
		return null
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("Invalid JSON: %s" % path)
	return parsed

func _read_all() -> void:
	var card_list: Variant = _read_json("cards.json")
	if card_list is Array:
		for card in card_list:
			if card is Dictionary and card.has("id"):
				cards[String(card["id"])] = card
	var hero_list: Variant = _read_json("heroes.json")
	if hero_list is Array:
		heroes = hero_list
	var preset_list: Variant = _read_json("presets.json")
	if preset_list is Array:
		presets = preset_list
	var trial_list: Variant = _read_json("trials.json")
	if trial_list is Array:
		trials = trial_list
	var faction_data: Variant = _read_json("factions.json")
	if faction_data is Dictionary:
		factions = faction_data
	var art_data: Variant = _read_json("art_manifest.json")
	if art_data is Dictionary:
		var cards_art: Variant = art_data.get("cards", {})
		if cards_art is Dictionary:
			art = cards_art

func hero(hero_id: String) -> Dictionary:
	for h in heroes:
		if String(h.get("id", "")) == hero_id:
			return h
	return {}

func card(card_id: String) -> Dictionary:
	return cards.get(card_id, {})

func presets_for(hero_id: String) -> Array:
	var out: Array = []
	for p in presets:
		if String(p.get("hero", "")) == hero_id:
			out.append(p)
	return out

func preset(hero_id: String, faction: String) -> Dictionary:
	for p in presets:
		if String(p.get("hero", "")) != hero_id:
			continue
		if String(p.get("faction", "")) == faction:
			return p
	# Presets store the chosen faction in the tagline; fall back to code suffix.
	for p in presets:
		if String(p.get("hero", "")) == hero_id:
			var code := String(p.get("code", ""))
			if code.ends_with(faction_code(faction)):
				return p
	return {}

func faction_list() -> Array:
	var seen: Dictionary = {}
	for card_data in cards.values():
		var faction := String(card_data.get("faction", "中立"))
		if faction != "" and faction != "中立":
			seen[faction] = true
	var out: Array = seen.keys()
	out.sort()
	return out

func faction_code(faction: String) -> String:
	match faction:
		"玄门": return "MEN"
		"四海": return "HAI"
		"山精": return "FOREST"
		"九幽": return "GHOST"
		"雷部": return "THUNDER"
		_: return faction

func card_count() -> int:
	return cards.size()
