# Everything the game remembers between launches: settings, best times, trophies and unlocked paint.
# Saved to user://leavitt-lanes.cfg (on the Mac: ~/Library/Application Support/Godot/app_userdata/Leavitt Lanes/).
class_name SaveData
extends RefCounted

const PATH := "user://leavitt-lanes.cfg"

# settings players can change from the lobby (Menu button)
var music := 0.85      # 0..1
var effects := 1.0     # 0..1
var laps := 3
var items_on := true
var cup_races := 3     # 1 = single races, 3 or 4 = a cup with points
var quality := 2       # 2 = best graphics, 1 = faster
var cpu_count := 4     # computer racers
var cpu_level := 1     # Pup, Wolf, T-Rex

# records per track id: {best_lap, best_lap_by, best_race, best_race_by}
var records := {}
# trophies per character id: {gold, silver, bronze}
var trophies := {}
var cups_finished := 0
var trex_cup_won := false

var cfg := ConfigFile.new()
var _disabled := false

func _init(disabled := false) -> void:
	_disabled = disabled # automated tests never touch the real save file
	if _disabled: return
	if cfg.load(PATH) != OK: return
	music = clampf(float(cfg.get_value("settings", "music", music)), 0.0, 1.0)
	effects = clampf(float(cfg.get_value("settings", "effects", effects)), 0.0, 1.0)
	laps = clampi(int(cfg.get_value("settings", "laps", laps)), 1, 5)
	items_on = bool(cfg.get_value("settings", "items_on", items_on))
	cup_races = int(cfg.get_value("settings", "cup_races", cup_races))
	if not cup_races in CUP_CHOICES: cup_races = 3
	quality = clampi(int(cfg.get_value("settings", "quality", quality)), 1, 2)
	cpu_count = clampi(int(cfg.get_value("settings", "cpu_count", cpu_count)), 0, 7)
	cpu_level = clampi(int(cfg.get_value("settings", "cpu_level", cpu_level)), 0, 2)
	# a damaged save file shouldn't stop the game from starting
	var r = cfg.get_value("progress", "records", {})
	if typeof(r) == TYPE_DICTIONARY: records = r
	var t = cfg.get_value("progress", "trophies", {})
	if typeof(t) == TYPE_DICTIONARY:
		for key in t:
			if typeof(t[key]) == TYPE_DICTIONARY: trophies[key] = t[key]
	cups_finished = int(cfg.get_value("progress", "cups_finished", 0))
	trex_cup_won = bool(cfg.get_value("progress", "trex_cup_won", false))

const CUP_CHOICES := [1, 3, 4]

func save() -> void:
	if _disabled: return
	cfg.set_value("settings", "music", music)
	cfg.set_value("settings", "effects", effects)
	cfg.set_value("settings", "laps", laps)
	cfg.set_value("settings", "items_on", items_on)
	cfg.set_value("settings", "cup_races", cup_races)
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "cpu_count", cpu_count)
	cfg.set_value("settings", "cpu_level", cpu_level)
	cfg.set_value("progress", "records", records)
	cfg.set_value("progress", "trophies", trophies)
	cfg.set_value("progress", "cups_finished", cups_finished)
	cfg.set_value("progress", "trex_cup_won", trex_cup_won)
	cfg.save(PATH)

# ---------------- records ----------------
func record(track_id: String) -> Dictionary:
	return records.get(track_id, {})

# returns which records were beaten: {lap = true, race = true}
func try_records(track_id: String, lap_time: float, race_time: float, who: String, track_laps: int) -> Dictionary:
	var r: Dictionary = records.get(track_id, {}).duplicate()
	var out := {}
	if lap_time > 0 and (not r.has("best_lap") or lap_time < float(r.best_lap)):
		r.best_lap = lap_time; r.best_lap_by = who; out.lap = true
	# race records only count for the standard 3-lap race, so they stay comparable
	if race_time > 0 and track_laps == 3 and (not r.has("best_race") or race_time < float(r.best_race)):
		r.best_race = race_time; r.best_race_by = who; out.race = true
	if not out.is_empty():
		records[track_id] = r
	return out

# ---------------- trophies and paint ----------------
func add_trophy(char_id: String, place: int) -> void:
	if place < 1 or place > 3: return
	var t: Dictionary = trophies.get(char_id, {gold = 0, silver = 0, bronze = 0}).duplicate()
	var key: String = ["gold", "silver", "bronze"][place - 1]
	t[key] = int(t.get(key, 0)) + 1
	trophies[char_id] = t

func total_trophies() -> Dictionary:
	var out := {gold = 0, silver = 0, bronze = 0}
	for c in trophies:
		for key in out: out[key] += int(trophies[c].get(key, 0))
	return out

# A paint job is unlocked when its rule is met (see Roster.PAINTS).
func paint_unlocked(p: Dictionary) -> bool:
	match p.get("unlock", ""):
		"": return true
		"cups1": return cups_finished >= 1
		"cups3": return cups_finished >= 3
		"gold": return total_trophies().gold >= 1
		"gold5": return total_trophies().gold >= 5
		"trex": return trex_cup_won
	return false

static func fmt_time(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60), fmod(t, 60.0)]
