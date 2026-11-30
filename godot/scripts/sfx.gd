# Sound effects, music and engines. Same CC0 recordings as the web game (godot/audio, listed in CREDITS.md).
# Each player's sounds go to their own bus, panned to their side of the split screen.
class_name Sfx
extends Node

const SOUNDS = {
	count3 = [["count.mp3"]], count2 = [["count.mp3"]], count1 = [["count.mp3"]], go = [["count.mp3", 1.5]],
	boost = [["boost.mp3"], ["boost-2.mp3"]], bonk = [["bonk-1.mp3"], ["bonk-2.mp3"]], bump = [["bump-1.mp3"], ["bump-2.mp3"]],
	land = [["land.mp3", 1.0, 0.8]], blocked = [["blocked-1.mp3"], ["blocked-2.mp3"]], shield = [["shield-1.mp3"], ["shield-2.mp3"]],
	oil = [["oil-1.mp3"], ["oil-2.mp3"]], slip = [["slip.mp3"]], lasso = [["lasso-1.mp3"], ["lasso-2.mp3"]], yanked = [["yanked.mp3"]],
	swap = [["swap-1.mp3"], ["swap-2.mp3"]], roar = [["roar-1.mp3"], ["roar-2.mp3"]], stomp = [["stomp.mp3"]],
	pickup = [["pickup-1.mp3"], ["pickup-2.mp3"]], spring = [["spring-1.mp3"], ["spring-2.mp3"]], lap = [["lap.mp3"]],
	finallap = [["final-lap.mp3"]], finish = [["fanfare.mp3", 0.94]], win = [["fanfare.mp3"]], select = [["select.mp3", 1.0, 0.6]],
	tick = [["select.mp3", 1.25, 0.5]], join = [["join.mp3"]], back = [["back.mp3"]], ready = [["ready.mp3"]],
	pause = [["pause.mp3", 1.0, 0.7]], unpause = [["pause.mp3", 1.15, 0.7]],
	spark1 = [["spark1.wav", 1.0, 0.7]], spark2 = [["spark2.wav", 1.0, 0.7]], spark3 = [["spark3.wav", 1.0, 0.7]],
	wisp = [["wisp.wav"]], rescue = [["rescue.wav"]], rexsteps = [["rexsteps.wav"]],
}

var streams := {}
var music_player: AudioStreamPlayer
var music_name := ""
var engines: Array = [] # [{k, player, own}]
var slot_of := {} # Kart -> screen slot
var n_players := 1
var paused := false
var volume := {master = 1.0, music = 0.7, sfx = 1.0}

func _ready() -> void:
	for i in 4:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "P%d" % (i + 1))
		AudioServer.set_bus_send(idx, "Master")
		AudioServer.add_bus_effect(idx, AudioEffectPanner.new())
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = linear_to_db(0.55)
	add_child(music_player)

func _stream(file: String) -> AudioStream:
	if streams.has(file): return streams[file]
	var path := "res://audio/sfx/" + file
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	streams[file] = s
	return s

func set_screens(humans: Array) -> void:
	slot_of.clear()
	n_players = max(1, humans.size())
	for i in humans.size(): slot_of[humans[i]] = i
	for i in 4:
		var pan := 0.0
		if n_players >= 3: pan = -0.45 if i % 2 == 0 else 0.45
		var bus := AudioServer.get_bus_index("P%d" % (i + 1))
		(AudioServer.get_bus_effect(bus, 0) as AudioEffectPanner).pan = pan

func play(name: String, k = null, vol := 1.0) -> void:
	if paused and not name in ["pause", "unpause", "select", "back"]: return
	var list = SOUNDS.get(name)
	if list == null: return
	var e: Array = list[randi() % list.size()]
	var s := _stream(e[0])
	if s == null: return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.pitch_scale = e[1] if e.size() > 1 else 1.0
	var v: float = (e[2] if e.size() > 2 else 1.0) * vol * volume.sfx
	# with more players on one TV, each player's sounds are a little quieter
	if k != null and n_players > 1: v *= 0.8
	p.volume_db = linear_to_db(max(0.0001, v))
	if k != null and slot_of.has(k): p.bus = "P%d" % (slot_of[k] + 1)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func countdown(n: int) -> void:
	play("count%d" % n if n > 0 else "go")

func play_music(name: String) -> void:
	if name == music_name and music_player.playing: return
	var path := "res://audio/music/%s.mp3" % name
	if not ResourceLoader.exists(path): return
	var s: AudioStreamMP3 = load(path)
	s.loop = name != "podium"
	music_name = name
	music_player.stream = s
	music_player.pitch_scale = 1.0
	music_player.volume_db = linear_to_db(0.55 * volume.music)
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
	for e in engines: e.player.stream_paused = on

# ---------- engines: one looping engine per player, pitched by speed ----------
func start_engines(humans: Array) -> void:
	stop_engines()
	for k in humans:
		var p := AudioStreamPlayer.new()
		var file: String = "saucer-loop.wav" if k.vehicle.id == "saucer" else "engine-loop.wav"
		var s = _stream(file)
		if s is AudioStreamWAV:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = s.get_length() * s.mix_rate if s.mix_rate > 0 else 0
		p.stream = s
		p.bus = "P%d" % (slot_of.get(k, 0) + 1)
		p.volume_db = -60
		add_child(p)
		p.play()
		engines.append({k = k, player = p})

func stop_engines() -> void:
	for e in engines: e.player.queue_free()
	engines.clear()

func update_engines() -> void:
	for e in engines:
		var k: Kart = e.k
		var f: float = clampf(abs(k.speed) / k.stats.maxSpeed, 0, 1.4)
		var saucer: bool = k.vehicle.id == "saucer"
		var pitch := (0.8 + f * 0.5) if saucer else (0.55 + f * 0.95)
		if k.boost_time > 0: pitch *= 1.08
		if k.y > 0.4: pitch *= 1.05
		if k.drifting: pitch *= 1.04
		e.player.pitch_scale = pitch
		var v: float = (0.12 + 0.25 * f + 0.12 * k.gas_in) * volume.sfx
		if k.finished: v *= 0.5
		if n_players > 1: v *= 0.75
		e.player.volume_db = linear_to_db(max(0.0001, v))
