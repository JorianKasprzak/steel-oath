class_name GameData
extends RefCounted

var tuning: Tuning
var settings: GameSettings
var cancel: CancelTable
var arena: ArenaData
var kit: CharacterKit
var attacks: Dictionary = {}
var abilities: Dictionary = {}
var weapons: Dictionary = {}
var ai_profiles: Dictionary = {}

static func load_default() -> GameData:
	var data := GameData.new()
	data.tuning = load("res://data/tuning.tres") as Tuning
	data.settings = load("res://data/settings.tres") as GameSettings
	data.cancel = load("res://data/cancel_table.tres") as CancelTable
	data.arena = load("res://data/arena.tres") as ArenaData
	data.kit = load("res://data/kit.tres") as CharacterKit
	_load_dir(data.attacks, "res://data/attacks")
	_load_dir(data.abilities, "res://data/abilities")
	_load_dir(data.weapons, "res://data/weapons")
	_load_dir(data.ai_profiles, "res://data/ai")
	return data

static func _load_dir(into: Dictionary, dirpath: String) -> void:
	var dir := DirAccess.open(dirpath)
	if dir == null:
		push_error("Missing data directory %s" % dirpath)
		return
	# Exported projects list imported resources as name.tres.remap.
	for name in dir.get_files():
		if name.ends_with(".import") or name.ends_with(".uid"):
			continue
		var load_path := "%s/%s" % [dirpath, name]
		if name.ends_with(".remap"):
			load_path = load_path.trim_suffix(".remap")
		elif not (name.ends_with(".tres") or name.ends_with(".res")):
			continue
		var res = load(load_path)
		if res == null or res.get("id") == null:
			push_error("Failed to load %s" % load_path)
			continue
		into[res.get("id")] = res

func weapon(id: String) -> WeaponData:
	return weapons[id]

func attack(id: String) -> AttackData:
	return attacks[id]

func ability(id: String) -> AbilityData:
	return abilities[id]

func profile(id: String) -> AIProfile:
	return ai_profiles[id]

func character_abilities_enabled() -> bool:
	return settings != null and settings.character_abilities_enabled

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if tuning == null:
		errors.append("tuning missing")
	if settings == null:
		errors.append("settings missing")
	if kit == null:
		errors.append("kit missing")
		return errors
	for wid in kit.weapon_ids:
		if not weapons.has(wid):
			errors.append("missing weapon %s" % wid)
			continue
		var w: WeaponData = weapons[wid]
		for aid in w.light_ids:
			if not attacks.has(aid):
				errors.append("%s missing attack %s" % [wid, aid])
		if w.heavy_id != "" and not attacks.has(w.heavy_id):
			errors.append("%s missing heavy %s" % [wid, w.heavy_id])
		for ab in w.ability_ids:
			if not abilities.has(ab):
				errors.append("%s missing ability %s" % [wid, ab])
	for ab in kit.character_ability_ids:
		if not abilities.has(ab):
			errors.append("missing character ability %s" % ab)
	return errors
