# Sound for Leavitt Lanes: effects, engines, tires, wind, room echo, ambience and music, mixed like a console racer.
# All effects are CC0; the Creakwood music is CC-BY 3.0 (all listed in CREDITS.md). See godot/audio/README.md for the mix layout and how to swap a sound.
#
# Buses (made in _ready):
#   Master  <- hard limiter, so four players at once never crackle
#   Music   <- ducks under big moments (finish, final lap, T-Rex)
#   UI      <- menu clicks, countdown
#   Amb     <- the track's background bed (night wind and crickets, the creaky house, the crypt)
#   World   <- gentle glue compressor; every player bus sends here
#   P1..P4  <- one per split-screen player: room echo (changes with where that player is) -> pan to their side of the TV
# Every racer has an engine. Your own kart is layered (engine on/off throttle, tires rolling, drift skid, wind, boost roar);
# the three nearest other racers are heard in your bus by distance, with a little Doppler as they pass.
class_name Sfx
extends Node

# name -> variants [file, pitch, volume]. A variant is picked at random and nudged in pitch/volume so repeats never
# sound copy-pasted. Files live in res://audio/sfx (missing files are skipped quietly).
const SOUNDS = {
	count3 = [["count.ogg"]], count2 = [["count.ogg"]], count1 = [["count.ogg"]], go = [["go.ogg"]],
	boost = [["boost-1.ogg"], ["boost-2.ogg"]], bonk = [["crash-1.ogg"], ["crash-2.ogg"], ["crash-3.ogg"]],
	bump = [["bump-1.ogg"], ["bump-2.ogg"], ["bump-3.ogg"]], land = [["land-1.ogg"], ["land-2.ogg"]],
	launch = [["launch.ogg"]], blocked = [["blocked.ogg"]], shield = [["shield.ogg"]],
	oil = [["oil.ogg"]], slip = [["slip.ogg"]], lasso = [["lasso.ogg"]], yanked = [["yanked.ogg"]],
	swap = [["swap.ogg"]], roar = [["roar-1.ogg"]], stomp = [["stomp.ogg"]],
	pickup = [["pickup.ogg"]], candy = [["candy.ogg"]], lap = [["lap.ogg"]], finallap = [["final-lap.ogg"]],
	finish = [["finish.ogg"]], win = [["win.ogg"]],
	select = [["ui-select.ogg"]], tick = [["ui-tick.ogg"]], join = [["ui-join.ogg"]], back = [["ui-back.ogg"]],
	ready = [["ui-ready.ogg"]], pause = [["ui-pause.ogg"]], unpause = [["ui-pause.ogg", 1.12]],
	spark1 = [["spark.ogg", 1.0, 0.55]], spark2 = [["spark.ogg", 1.12, 0.65]], spark3 = [["spark.ogg", 1.25, 0.75]],
	wisp = [["wisp.ogg"]], rescue = [["rescue.ogg"]], rexsteps = [["rexsteps.ogg"]],
	eggs = [["throw.ogg"]], weed = [["weed.ogg"]], bat = [["bat.ogg"]], chicken = [["chicken-1.ogg"], ["chicken-2.ogg"]],
	clocktick = [["clock-tick.ogg"]], clocktock = [["clock-tock.ogg"]],
	hands = [["hands.ogg"]], ghost = [["ghost.ogg"]], sputter = [["sputter.ogg"]], throw = [["throw.ogg"]],
	# Jordan's picks (2026-12-13): the Rocket Boost item, item hits, wheel and engine-part accents
	rocket = [["rocket.ogg"]], egghit = [["egg-smash.ogg"]], chickenboom = [["chicken-boom.ogg"]],
	squeal = [["squeal.ogg"]], squeak = [["squeak-1.ogg"], ["squeak-2.ogg"], ["squeak-3.ogg"]],
	driftpop = [["drift-pop.ogg", 1.0, 0.8], ["drift-pop.ogg", 1.15, 0.6], ["drift-pop.ogg", 0.9, 0.7]],
}
# each engine part adds its own sound on top of the vehicle's engine (Putt-Putt adds none)
const ENGINE_PARTS = {rocket = "eng-rocket.ogg", zippy = "eng-zippy.ogg", drift = "eng-drift.ogg"}
# Monster Wheels roll on chunky tires everywhere (road and dirt)
const MONSTER_ROLL := "roll-monster.ogg"
# sounds that are the player's own UI: not placed in the world, never echoed
const UI = ["count3", "count2", "count1", "go", "select", "tick", "join", "back", "ready", "pause", "unpause"]
# how far other racers' sounds carry (meters)
const HEAR := 48.0
# big moments push the music down for a moment: name -> [dB, seconds]
const DUCK = {finish = [-9.0, 3.0], win = [-12.0, 4.0], finallap = [-8.0, 2.4], lap = [-4.0, 1.2], stomp = [-6.0, 1.6],
	roar = [-5.0, 1.6], go = [-3.0, 1.0], chickenboom = [-4.0, 1.0]}
# room echo presets [room_size, damping, wet, predelay ms]
const ROOMS = {
	outside = [0.25, 0.6, 0.05, 30.0], hall = [0.82, 0.35, 0.30, 45.0], room = [0.6, 0.5, 0.24, 25.0],
	attic = [0.42, 0.75, 0.2, 12.0], crypt = [0.9, 0.2, 0.42, 60.0],
}
# looping beds per area; spots = short one-shots dropped in now and then
const AMBIENCE = {
	outside = {bed = "amb-night.ogg", vol = 0.2, spots = ["owl.ogg", "thunder.ogg", "crow.ogg"], every = [9.0, 20.0]},
	inside = {bed = "amb-house.ogg", vol = 0.3, spots = ["creak-1.ogg", "creak-2.ogg", "door.ogg"], every = [6.0, 14.0]},
	crypt = {bed = "amb-crypt.ogg", vol = 0.32, spots = ["drip.ogg"], every = [3.0, 7.0]},
}
const NEAR_VOICES := 3

var streams := {}
var loops := {}
var music_player: AudioStreamPlayer
var music_name := ""
var n_players := 1
var paused := false
var volume := {master = 1.0, music = 0.85, sfx = 1.0}
var track = null
var all_karts: Array = []
var listeners: Array = [] # one per human: {k, bus, own{}, near[], room, wet, size, damp}
var slot_of := {} # Kart -> screen slot
var last_pos := {} # Kart -> Vector3 (for velocity / Doppler)
var vel := {}
var duck_db := 0.0
var duck_until := 0.0
var music_base_db := -5.0
var amb_players := {}
var amb_next := 0.0
var clock := 0.0
var playing_count := {} # "bus|name" -> live voices (voice limiting)

func _ready() -> void:
	_bus("Music", "Master")
	_bus("UI", "Master")
	_bus("Amb", "Master")
	var w := _bus("World", "Master")
	var glue := AudioEffectCompressor.new()
	glue.threshold = -14.0; glue.ratio = 2.5; glue.attack_us = 8000; glue.release_ms = 180; glue.gain = 1.5
	AudioServer.add_bus_effect(w, glue)
	for i in 4:
		var b := _bus("P%d" % (i + 1), "World")
		var verb := AudioEffectReverb.new()
		verb.dry = 1.0; verb.wet = 0.05; verb.room_size = 0.25; verb.damping = 0.6; verb.spread = 0.8; verb.hipass = 0.15
		AudioServer.add_bus_effect(b, verb)
		AudioServer.add_bus_effect(b, AudioEffectPanner.new())
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	lim.pre_gain_db = 0.0
	AudioServer.add_bus_effect(0, lim)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	for a in AMBIENCE:
		var p := AudioStreamPlayer.new()
		p.bus = "Amb"
		p.volume_db = -80
		add_child(p)
		amb_players[a] = {player = p, level = 0.0}

func _bus(name: String, send: String) -> int:
	var idx := AudioServer.get_bus_index(name)
	if idx >= 0: return idx
	idx = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, name)
	AudioServer.set_bus_send(idx, send)
	return idx

func _stream(file: String) -> AudioStream:
	if streams.has(file): return streams[file]
	var path := "res://audio/sfx/" + file
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	streams[file] = s
	return s

# a looping copy of a sound (the one-shot copy stays as it is)
func _loop(file: String) -> AudioStream:
	if loops.has(file): return loops[file]
	var s = _stream(file)
	if s != null:
		s = s.duplicate()
		if s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		elif "loop" in s:
			s.loop = true
	loops[file] = s
	return s

func set_screens(humans: Array) -> void:
	slot_of.clear()
	n_players = max(1, humans.size())
	for i in humans.size(): slot_of[humans[i]] = i
	for i in 4:
		var pan := 0.0
		if n_players >= 3: pan = -0.4 if i % 2 == 0 else 0.4
		var bus := AudioServer.get_bus_index("P%d" % (i + 1))
		(AudioServer.get_bus_effect(bus, 1) as AudioEffectPanner).pan = pan

# ---------- one-shot effects ----------
# k = the racer it happened to. Its own player hears it fully; other players nearby hear it by distance.
func play(name: String, k = null, vol := 1.0) -> void:
	if paused and not name in ["pause", "unpause", "select", "back"]: return
	var list = SOUNDS.get(name)
	if list == null: return
	var e: Array = list[randi() % list.size()]
	var s := _stream(e[0])
	if s == null: return
	var base: float = (e[2] if e.size() > 2 else 1.0) * vol * volume.sfx
	var pitch: float = e[1] if e.size() > 1 else 1.0
	if not name in UI: pitch *= randf_range(0.96, 1.04)
	if DUCK.has(name) and (k == null or k.is_human): duck(DUCK[name][0], DUCK[name][1])
	if k == null or name in UI or listeners.is_empty():
		var bus := "UI"
		if k != null and slot_of.has(k) and not name in UI: bus = "P%d" % (slot_of[k] + 1)
		_fire(s, bus, base, pitch, name)
		return
	for L in listeners:
		var g := 1.0
		if L.k != k:
			var d: float = _pos(L.k).distance_to(_pos(k))
			if d > HEAR: continue
			g = _atten(d) * 0.8
		if n_players > 1: g *= 0.85
		_fire(s, L.bus, base * g * randf_range(0.92, 1.0), pitch, name)

# a sound from a spot in the world (the clock tower's pendulum): each player hears it by their distance to it
func play_at(name: String, pos: Vector3, vol := 1.0, reach := 70.0) -> void:
	if paused: return
	var list = SOUNDS.get(name)
	if list == null: return
	var e: Array = list[randi() % list.size()]
	var s := _stream(e[0])
	if s == null: return
	var base: float = (e[2] if e.size() > 2 else 1.0) * vol * volume.sfx
	for L in listeners:
		var d: float = _pos(L.k).distance_to(pos)
		if d > reach: continue
		var t := clampf((d - 6.0) / (reach - 6.0), 0.0, 1.0)
		var g := pow(1.0 - t, 2.0)
		if n_players > 1: g *= 0.85
		_fire(s, L.bus, base * g, 1.0, name)

func _fire(s: AudioStream, bus: String, v: float, pitch: float, name: String) -> void:
	if v < 0.01: return
	var key := bus + "|" + name
	if playing_count.get(key, 0) >= 3: return # never stack more than 3 of the same sound in one player's ears
	playing_count[key] = playing_count.get(key, 0) + 1
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(v)
	add_child(p)
	p.play()
	p.finished.connect(func():
		playing_count[key] = max(0, playing_count.get(key, 1) - 1)
		p.queue_free())

# sounds for a computer racer's events, heard by players near it
func kart_event(e: String, k) -> void:
	extra_event(e, k)
	match e:
		"boost":
			if not k.events.has("use:rocket"): play("boost", k)
		"bonk", "land", "slip", "stomp", "roar", "lasso", "swap", "blocked", "shield", "wisp", "rescue":
			play(e, k)
		"bump": play("bump", k, 0.7)
		"launch": play("launch", k)
		"lassoed": play("yanked", k)
		"swapped": play("swap", k)
		"sputter": play("sputter", k)
		_:
			if e.begins_with("use:"): use_item(e.substr(4), k)

# ---------- racer voices ----------
# What each racer says when something happens to them (Jordan's picks, 2026-12-13): audio/sfx/voice/<racer>-<moment>.ogg.
# Moments: start (GO), boost (big boosts only), item, pass, hit, drop (lost a place), win (top 3), lose.
# Batsy the rescue bat has its own set (batsy-*.ogg). Their own player hears it fully; other players nearby by distance.
# One racer never talks over themselves: a short wait after each line (hits can cut in sooner).
const VOICE_GAP = {"start": 2.0, "boost": 4.0, "item": 2.5, "pass": 3.0, "hit": 1.5, "drop": 3.0, "win": 0.0, "lose": 0.0}
const VOICE_REACH := 24.0
var _voice_next := {} # racer (or "batsy") -> time it may speak again
var _voice_left := {} # racer -> the moment it is saying now and when it ends

func voice(moment: String, k, who := "") -> void:
	if paused or k == null: return
	var id: String = who if who != "" else str(k.character.get("id", ""))
	var s := _stream("voice/%s-%s.ogg" % [id, moment])
	if s == null: return
	var now := Time.get_ticks_msec() / 1000.0
	var key = k if who == "" else who
	var urgent: bool = moment in ["start", "hit", "win", "lose"]
	if now < _voice_next.get(key, 0.0) and not (urgent and _voice_left.get(key, "") != moment): return
	_voice_next[key] = now + max(VOICE_GAP.get(moment, 2.5), s.get_length())
	_voice_left[key] = moment
	var base: float = 0.95 * volume.sfx
	if listeners.is_empty():
		var bus := "P%d" % (slot_of[k] + 1) if slot_of.has(k) else "UI"
		_fire(s, bus, base, 1.0, "voice:" + id)
		return
	for L in listeners:
		var g := 1.0
		if L.k != k:
			var d: float = _pos(L.k).distance_to(_pos(k))
			if d > VOICE_REACH: continue
			g = _atten(d) * 0.5
		if n_players > 1: g *= 0.85
		_fire(s, L.bus, base * g, 1.0, "voice:" + id)

# Which line a racer says for this frame's events: getting hit beats using an item beats a boost.
func voice_for_events(k) -> void:
	var cue := ""
	for e in k.events:
		if e.begins_with("hit:") or e in ["slip", "stomp", "lassoed", "swapped"]: cue = "hit"; break
		if cue != "item" and (e.begins_with("use:") or e in ["lasso", "swap"]): cue = "item"
		elif cue == "" and e == "boost" and (k.boost_tier >= 3 or (k.boost_tier == 0 and k.boost_time >= 1.4)): cue = "boost" # rocket starts, rocket items, the biggest drift boosts
		elif e == "rescue": voice("start", k, "batsy") # Batsy squeaks as she scoops you up
	if "use:bat" in k.events: voice("item", k, "batsy")
	if cue != "": voice(cue, k)

# sounds every racer's events get on top of the basics (human and computer racers alike):
# the Rocket Boost item's own blast, item hits, and Bouncy Balloon squeaks
func extra_event(e: String, k) -> void:
	match e:
		"use:rocket": play("rocket", k)
		"hit:dino": play("egghit", k)
		"hit:chicken": play("chickenboom", k)
		"land", "bump":
			if _wheels(k) == "bouncy": play("squeak", k, 0.8 if e == "land" else 0.5)

func _wheels(k) -> String:
	return k.wheels.get("id", "standard") if "wheels" in k and k.wheels is Dictionary else "standard"

func _engine_part(k) -> String:
	return k.engine.get("id", "putt") if "engine" in k and k.engine is Dictionary else "putt"

# the sound of using each item
func use_item(id: String, k) -> void:
	match id:
		"oil": play("oil", k)
		"eggs": play("eggs", k)
		"weed": play("weed", k)
		"bat": play("bat", k)
		"chicken": play("chicken", k)
		"hands": play("hands", k)
		"ghost": play("ghost", k)

func countdown(n: int) -> void:
	play("count%d" % n if n > 0 else "go")

func duck(db: float, seconds: float) -> void:
	duck_db = min(duck_db, db)
	duck_until = max(duck_until, clock + seconds)

# ---------- music ----------
func play_music(name: String) -> void:
	if name == music_name and music_player.playing: return
	var path := ""
	for ext in ["ogg", "mp3"]:
		if ResourceLoader.exists("res://audio/music/%s.%s" % [name, ext]):
			path = "res://audio/music/%s.%s" % [name, ext]
			break
	if path == "": return
	var s: AudioStream = load(path)
	s = s.duplicate()
	if "loop" in s: s.loop = name != "podium"
	music_name = name
	music_player.stream = s
	music_player.pitch_scale = 1.0
	# music sits under the race (engines and effects are the star), a bit louder in menus
	music_base_db = -1.5 if name in ["creakwood"] else 0.0
	music_player.volume_db = music_base_db + linear_to_db(max(0.0001, volume.music))
	music_player.play()
	if name == "podium" and not music_player.finished.is_connected(_after_podium):
		music_player.finished.connect(_after_podium)

func _after_podium() -> void:
	if music_name == "podium": play_music("menu")

func stop_music() -> void:
	music_player.stop()
	music_name = ""

func music_tempo(mul: float) -> void:
	music_player.pitch_scale = mul

func set_paused(on: bool) -> void:
	paused = on
	music_player.stream_paused = on
	for L in listeners:
		for p in L.own.values(): p.stream_paused = on
		for v in L.near: v.player.stream_paused = on
	for a in amb_players.values(): a.player.stream_paused = on
	# muffle the world while the pause menu is up
	AudioServer.set_bus_mute(AudioServer.get_bus_index("World"), on)

# ---------- engines, tires, wind, rooms ----------
func start_engines(humans: Array, karts: Array = [], trk = null) -> void:
	stop_engines()
	track = trk
	all_karts = karts if not karts.is_empty() else humans
	last_pos.clear(); vel.clear()
	for k in all_karts: last_pos[k] = _pos(k)
	for k in humans:
		var bus := "P%d" % (slot_of.get(k, 0) + 1)
		var own := {}
		var eng := _engine_files(k)
		own.on = _layer(eng[0], bus)
		own.off = _layer(eng[1], bus)
		var monster := _wheels(k) == "monster"
		own.roll = _layer(MONSTER_ROLL if monster else "roll-road.ogg", bus)
		own.wood = _layer("roll-wood.ogg", bus)
		own.dirt = _layer(MONSTER_ROLL if monster else "roll-dirt.ogg", bus)
		var part := _engine_part(k)
		if ENGINE_PARTS.has(part): own.part = _layer(ENGINE_PARTS[part], bus)
		own.skid = _layer("skid.ogg", bus)
		own.wind = _layer("wind.ogg", bus)
		own.burn = _layer("boost-loop.ogg", bus)
		var near := []
		for j in NEAR_VOICES:
			near.append({player = _layer(eng[0], bus), k = null, level = 0.0, pitch = 1.0, file = eng[0]})
		listeners.append({k = k, bus = bus, own = own, near = near, wet = 0.05, size = 0.25, damp = 0.6, pre = 30.0, gas = 0.0,
			part = part, pops = [], was_drifting = false, squeak_at = 0.0})

func _engine_files(k) -> Array:
	match k.vehicle.id:
		"saucer": return ["saucer-on.ogg", "saucer-off.ogg"]
		"bike": return ["bike-on.ogg", "bike-off.ogg"]
		_: return ["kart-on.ogg", "kart-off.ogg"]

func _layer(file: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _loop(file)
	p.bus = bus
	p.volume_db = -80
	add_child(p)
	if p.stream != null:
		p.play(randf() * max(0.01, p.stream.get_length() - 0.05))
	return p

func stop_engines() -> void:
	for L in listeners:
		for p in L.own.values(): p.queue_free()
		for v in L.near: v.player.queue_free()
	listeners.clear()
	all_karts = []
	for a in amb_players.values():
		a.level = 0.0
		_setv(a.player, 0.0)

func _pos(k) -> Vector3:
	return Vector3(k.x, k.y + k.ground_y if "ground_y" in k else k.y, k.z)

func _atten(d: float) -> float:
	# full within 4 m, then falls off smoothly to silence at HEAR
	var t := clampf((d - 4.0) / (HEAR - 4.0), 0.0, 1.0)
	return pow(1.0 - t, 2.2)

# engine "rpm" 0..1.3 from speed and throttle (revs a little when you press gas standing still)
func _rpm(k) -> float:
	var f: float = clampf(abs(k.speed) / max(1.0, k.stats.maxSpeed), 0.0, 1.4)
	var r: float = 0.18 + f * 0.82 + (1.0 - clampf(f * 3.0, 0, 1)) * 0.22 * k.gas_in
	if k.y > 0.4: r += 0.08 # wheels in the air spin free
	if k.boost_time > 0: r += 0.06
	return r

func _engine_pitch(k, r: float) -> float:
	match k.vehicle.id:
		"saucer": return 0.75 + r * 0.55
		"bike": return 0.6 + r * 0.85
		_: return 0.55 + r * 0.9

func _setv(p: AudioStreamPlayer, v: float, pitch := -1.0) -> void:
	if p == null or p.stream == null: return
	p.volume_db = linear_to_db(max(0.00001, v))
	if pitch > 0: p.pitch_scale = pitch

func _room_for(k) -> String:
	if k.branch != null: return "crypt"
	if track == null: return "outside"
	var d: float = k.track_dist
	for z in track.def.get("interiors", []):
		if track.in_range(d, z.from - 4, z.to + 4):
			var h: float = z.get("roofH", 7.0)
			return "hall" if h >= 9.0 else ("room" if h >= 6.5 else "attic")
	return "outside"

func _surface_for(k) -> String:
	if k.offroad: return "dirt"
	if k.branch != null: return "wood"
	if track == null: return "road"
	var d: float = k.track_dist
	for s in track.def.get("surfaces", []):
		if track.in_range(d, s.from, s.to):
			var st = track.def.get("styles", {}).get(s.style, {})
			if st.get("planks", false): return "wood"
			break
	return "road"

func update_engines(dt := -1.0) -> void:
	if dt < 0: dt = get_process_delta_time()
	dt = clampf(dt, 0.001, 0.1)
	clock += dt
	for k in all_karts:
		var p := _pos(k)
		var v: Vector3 = (p - last_pos.get(k, p)) / dt
		vel[k] = vel.get(k, v).lerp(v, 0.3)
		last_pos[k] = p
	var sfxv: float = volume.sfx
	var many := 0.9 if n_players > 1 else 1.0
	for L in listeners:
		var k = L.k
		var f: float = clampf(abs(k.speed) / max(1.0, k.stats.maxSpeed), 0.0, 1.4)
		var r: float = _rpm(k)
		var pitch: float = _engine_pitch(k, r)
		L.gas = lerpf(L.gas, k.gas_in if not k.finished else 0.0, 1.0 - exp(-dt * 8.0))
		var air: bool = k.y > 0.12
		var eng := (0.55 + 0.45 * f) * sfxv * many * (0.5 if k.finished else 1.0)
		_setv(L.own.on, eng * (0.25 + 0.75 * L.gas), pitch)
		_setv(L.own.off, eng * (0.85 - 0.6 * L.gas), pitch * 0.97)
		# tires: road / planks / dirt rumble rises with speed; silent in the air
		var surf := _surface_for(k)
		var roll := 0.0 if air else clampf(f * 1.1, 0, 1) * 0.45 * sfxv * many
		_setv(L.own.roll, roll if surf == "road" else 0.0, 0.8 + f * 0.4)
		_setv(L.own.wood, roll * 1.1 if surf == "wood" else 0.0, 0.85 + f * 0.3)
		_setv(L.own.dirt, roll * 1.3 if surf == "dirt" else 0.0, 0.8 + f * 0.35)
		var skid := 0.0
		if k.drifting and not air: skid = clampf(0.25 + f, 0, 1) * (0.42 + 0.1 * k.drift_tier())
		_setv(L.own.skid, skid * sfxv * many, 0.95 + 0.04 * k.drift_tier())
		var wind := pow(clampf(f, 0, 1.3), 2.0) * 0.22 + (0.12 if air else 0.0)
		_setv(L.own.wind, wind * sfxv * many, 0.85 + f * 0.3)
		_setv(L.own.burn, (0.45 if k.boost_time > 0 else 0.0) * sfxv * many, 1.0)
		_update_parts(L, k, f, pitch, eng, air)
		# the nearest other racers' engines, with Doppler
		_update_near(L, dt, sfxv * many)
		# room echo follows where this player is
		var preset: Array = ROOMS[_room_for(k)]
		var a := 1.0 - exp(-dt * 3.0)
		L.size = lerpf(L.size, preset[0], a); L.damp = lerpf(L.damp, preset[1], a)
		L.wet = lerpf(L.wet, preset[2], a); L.pre = lerpf(L.pre, preset[3], a)
		var verb := AudioServer.get_bus_effect(AudioServer.get_bus_index(L.bus), 0) as AudioEffectReverb
		verb.room_size = L.size; verb.damping = L.damp; verb.wet = L.wet; verb.predelay_msec = L.pre
	_update_ambience(dt)
	_update_music(dt)

# engine-part layer, Drift Pipes pops, Slick squeal, Bouncy squeaks (own kart only)
func _update_parts(L: Dictionary, k, f: float, pitch: float, eng: float, air: bool) -> void:
	if L.own.has("part"):
		var v := 0.0
		match L.part:
			"rocket": v = eng * (0.15 + 0.85 * pow(clampf(f, 0, 1), 1.5)) * 0.9 # roars louder the faster you go
			"zippy": v = eng * (0.3 + 0.7 * L.gas) * 0.75
			"drift": v = eng * (0.45 + 0.35 * L.gas) * 0.8
		_setv(L.own.part, v, pitch * (1.08 if L.part == "zippy" else 0.95))
	# Drift Pipes: a few backfire pops when you let off the gas at speed
	if L.part == "drift":
		if L.get("gas_was", 0.0) > 0.6 and L.gas < 0.45 and f > 0.45 and L.pops.is_empty():
			var n := randi_range(2, 3)
			for i in n: L.pops.append(clock + 0.05 + i * randf_range(0.12, 0.22))
		while not L.pops.is_empty() and clock >= L.pops[0]:
			L.pops.pop_front()
			play("driftpop", k, 0.9)
		L.gas_was = L.gas
	var drifting: bool = k.drifting and not air
	match _wheels(k):
		"slick":
			if drifting and not L.was_drifting and f > 0.3: play("squeal", k, 0.75)
		"bouncy":
			if drifting and clock >= L.squeak_at:
				play("squeak", k, 0.4)
				L.squeak_at = clock + randf_range(1.2, 2.5)
	L.was_drifting = drifting

func _update_near(L: Dictionary, dt: float, gain: float) -> void:
	var me = L.k
	var mp := _pos(me)
	var cands := []
	for k in all_karts:
		if k == me: continue
		var d: float = mp.distance_to(_pos(k))
		if d < HEAR: cands.append([d, k])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var want := []
	for c in cands.slice(0, NEAR_VOICES): want.append(c[1])
	# keep voices on racers that are still close; give free voices to new ones
	for v in L.near:
		if v.k != null and not want.has(v.k): v.k = null if v.level < 0.02 else v.k
	for k in want:
		var has := false
		for v in L.near:
			if v.k == k: has = true
		if has: continue
		for v in L.near:
			if v.k == null:
				v.k = k
				v.level = 0.0
				var file: String = _engine_files(k)[0]
				if file != v.file:
					v.file = file
					v.player.stream = _loop(file)
					if v.player.stream != null: v.player.play(randf() * 0.5)
				break
	for v in L.near:
		var target := 0.0
		var pitch: float = v.pitch
		if v.k != null:
			var k = v.k
			var to: Vector3 = _pos(k) - mp
			var d: float = to.length()
			if want.has(k):
				target = _atten(d) * (0.35 + 0.35 * clampf(abs(k.speed) / max(1.0, k.stats.maxSpeed), 0, 1))
			# Doppler (a bit stronger than real life so passing someone is easy to hear)
			var dir: Vector3 = to / max(0.001, d)
			var closing: float = -(vel.get(k, Vector3.ZERO) - vel.get(me, Vector3.ZERO)).dot(dir)
			var dop := clampf(1.0 + closing / 340.0 * 2.5, 0.85, 1.18)
			pitch = _engine_pitch(k, _rpm(k)) * dop * (1.0 + 0.03 * sin(float(k.get_instance_id() % 7)))
			if target <= 0.0 and v.level < 0.02: v.k = null
		v.level = lerpf(v.level, target, 1.0 - exp(-dt * 6.0))
		v.pitch = lerpf(v.pitch, pitch, 1.0 - exp(-dt * 10.0))
		_setv(v.player, v.level * gain, v.pitch)

func _update_ambience(dt: float) -> void:
	if listeners.is_empty():
		for a in amb_players.values(): _setv(a.player, 0.0)
		return
	var share := {outside = 0.0, inside = 0.0, crypt = 0.0}
	for L in listeners:
		var room := _room_for(L.k)
		share["crypt" if room == "crypt" else ("outside" if room == "outside" else "inside")] += 1.0 / listeners.size()
	for a in AMBIENCE:
		var A: Dictionary = amb_players[a]
		var p: AudioStreamPlayer = A.player
		if p.stream == null:
			p.stream = _loop(AMBIENCE[a].bed)
			if p.stream != null: p.play(randf() * 5.0)
		A.level = lerpf(A.level, share[a], 1.0 - exp(-dt * 1.5))
		_setv(p, A.level * AMBIENCE[a].vol * volume.sfx)
	# now and then an owl, a creak or a drip in the area most players are in
	if clock >= amb_next:
		var best := "outside"
		for a in share: if share[a] > share[best]: best = a
		var spots: Array = AMBIENCE[best].spots
		var s := _stream(spots[randi() % spots.size()])
		if s != null: _fire(s, "Amb", randf_range(0.1, 0.18) * volume.sfx, randf_range(0.94, 1.04), "spot")
		var ev: Array = AMBIENCE[best].every
		amb_next = clock + randf_range(ev[0], ev[1])

func _update_music(dt: float) -> void:
	if clock > duck_until: duck_db = lerpf(duck_db, 0.0, 1.0 - exp(-dt * 1.2))
	music_player.volume_db = music_base_db + duck_db + linear_to_db(max(0.0001, volume.music))
