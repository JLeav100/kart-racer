# Racers and vehicles (same list and handling numbers as the web game's src/roster.js).
# maxSpeed m/s, accel m/s², turn rad/s, grip = how fast sideways sliding stops,
# offroad = top speed multiplier on grass, radius for bumping.
class_name Roster
extends RefCounted

const PLAYER_COLORS = [Color("#ff4d5e"), Color("#3da5ff"), Color("#45e07a"), Color("#ffd23d")]

const CHARACTERS = [
	{id = "robot", name = "Robot", color = Color("#9fb4c8"), accent = Color("#ffc93c"), seated = 1.35},
	{id = "alien", name = "Alien", color = Color("#6fdc4a"), accent = Color("#b84cff"), seated = 1.35},
	{id = "ghost", name = "Ghost", color = Color("#e8f0ff"), accent = Color("#7ad7ff"), seated = 1.3},
	{id = "cowboy", name = "Cowboy", color = Color("#b5652b"), accent = Color("#f2d16b"), seated = 1.45},
	{id = "cowgirl", name = "Cowgirl", color = Color("#ff6fae"), accent = Color("#ffffff"), seated = 1.45},
	{id = "frankie", name = "Frankie", color = Color("#5f9a55"), accent = Color("#2a2a2a"), seated = 1.5},
	{id = "bride", name = "Bride", color = Color("#f2f2f2"), accent = Color("#2a2a2a"), seated = 1.45},
	{id = "angel-girl", name = "Angel Girl", color = Color("#fff6d8"), accent = Color("#ffd23d"), seated = 1.4},
	{id = "angel-boy", name = "Angel Boy", color = Color("#dff1ff"), accent = Color("#ffd23d"), seated = 1.4},
	{id = "chicken", name = "Chicken", color = Color("#ffffff"), accent = Color("#ff4d3d"), seated = 1.25},
	{id = "banana", name = "Banana", color = Color("#ffe135"), accent = Color("#6b4a1f"), seated = 1.4},
]

const VEHICLES = [
	{id = "kart", name = "Go-Kart",
		stats = {maxSpeed = 28.0, accel = 17.0, turn = 2.25, grip = 9.0, offroad = 0.5, radius = 1.3, lean = 0.06, hover = 0.0},
		model = {length = 3.1, yaw = PI / 2, seat = Vector3(0, 0.45, -0.35), exhaust = Vector3(0, 0.45, -1.5), sparks = [Vector2(-0.85, -1.0), Vector2(0.85, -1.0)]}},
	{id = "bike", name = "Motorcycle",
		stats = {maxSpeed = 28.5, accel = 19.0, turn = 2.45, grip = 7.0, offroad = 0.45, radius = 1.0, lean = 0.35, hover = 0.0},
		model = {length = 2.7, yaw = PI / 2, seat = Vector3(0, 0.78, -0.2), exhaust = Vector3(0.2, 0.5, -1.3), sparks = [Vector2(0, -1.3)]}},
	{id = "saucer", name = "Alien Ship",
		stats = {maxSpeed = 29.0, accel = 15.0, turn = 2.05, grip = 5.0, offroad = 0.75, radius = 1.45, lean = 0.2, hover = 0.55},
		model = {width = 2.9, yaw = 0.0, seat = Vector3(0, 0.98, 0), exhaust = Vector3(0, 0.6, -1.5), sparks = [Vector2(-0.9, -1.0), Vector2(0.9, -1.0)], driver_scale = 0.85, dome = Vector2(0.93, 1.08)}},
]

# ---------------- build your ride ----------------
# Every racer has six stat bars (0-10): Speed, Acceleration, Handling, Drift, Weight, Off-road.
# The ride sets the starting bars, then the engine, the wheels and the racer's weight class add or take away.
const STAT_KEYS = ["speed", "accel", "handling", "drift", "weight", "offroad"]
const STAT_NAMES = {speed = "Speed", accel = "Acceleration", handling = "Handling", drift = "Drift", weight = "Weight", offroad = "Off-road"}

const BODY_BARS = {
	kart = {speed = 5, accel = 5, handling = 5, drift = 5, weight = 5, offroad = 4},
	bike = {speed = 4, accel = 6, handling = 7, drift = 6, weight = 3, offroad = 3},
	saucer = {speed = 6, accel = 4, handling = 4, drift = 4, weight = 5, offroad = 7},
}

const ENGINES = [
	{id = "putt", name = "Putt-Putt", desc = "Nice and even", bars = {}, flame = Color("#ffb347")},
	{id = "rocket", name = "Rocket Engine", desc = "Huge top speed, slow to get going", bars = {speed = 3, accel = -3, weight = 1}, flame = Color("#ff5a2a")},
	{id = "zippy", name = "Zippy Twin", desc = "Jumps off the line", bars = {accel = 3, speed = -2, weight = -1}, flame = Color("#5dff8a")},
	{id = "drift", name = "Drift Pipes", desc = "Drift sparks come faster", bars = {drift = 3, handling = 1, speed = -1, accel = -1}, flame = Color("#d64fff")},
]

const WHEELS = [
	{id = "standard", name = "Standard Wheels", desc = "Good at everything", bars = {}},
	{id = "monster", name = "Monster Wheels", desc = "Rolls over grass and mud", bars = {offroad = 4, weight = 1, handling = -2, speed = -1}},
	{id = "slick", name = "Slick Wheels", desc = "Fast and slidey", bars = {speed = 2, drift = 1, handling = -1, offroad = -2}},
	{id = "bouncy", name = "Bouncy Balloons", desc = "Quick and nimble, but light", bars = {accel = 2, handling = 2, speed = -2, weight = -2}},
]

# Paint jobs for the ride. The first two are open from the start; the rest are unlocked by playing cups
# (SaveData.paint_unlocked). "tint" multiplies the ride's own texture.
const PAINTS = [
	{id = "classic", name = "Racer Colors", desc = "Matches your racer"},
	{id = "pearl", name = "Pearl White", desc = "Clean and shiny", tint = Color("#ffffff"), roughness = 0.25, metallic = 0.2},
	{id = "midnight", name = "Midnight Blue", desc = "Finish a cup to unlock", tint = Color("#5d73ff"), roughness = 0.3, metallic = 0.4, unlock = "cups1"},
	{id = "ruby", name = "Ruby Red", desc = "Finish 3 cups to unlock", tint = Color("#ff4a5c"), roughness = 0.3, metallic = 0.4, unlock = "cups3"},
	{id = "gold", name = "Solid Gold", desc = "Win a cup to unlock", tint = Color("#ffe066"), roughness = 0.28, metallic = 0.35, unlock = "gold"},
	{id = "dino", name = "Dino Green", desc = "Win a cup on T-Rex level to unlock", tint = Color("#6ef06a"), roughness = 0.35, metallic = 0.3, unlock = "trex"},
]

# weight class of each racer
const CLASSES = {
	light = {name = "Light", bars = {accel = 1, handling = 1, speed = -1, weight = -3}},
	medium = {name = "Medium", bars = {}},
	heavy = {name = "Heavy", bars = {speed = 1, accel = -1, weight = 3}},
}
const CHARACTER_CLASS = {
	"robot": "heavy", "frankie": "heavy", "bride": "medium", "alien": "medium", "cowboy": "medium", "cowgirl": "medium",
	"ghost": "light", "angel-girl": "light", "angel-boy": "light", "chicken": "light", "banana": "light",
}

static func class_of(char_id: String) -> Dictionary:
	return CLASSES[CHARACTER_CLASS.get(char_id, "medium")]

static func bars(char_i: int, veh_i: int, eng_i: int, whl_i: int) -> Dictionary:
	var c: Dictionary = CHARACTERS[char_i]
	var v: Dictionary = VEHICLES[veh_i]
	var out: Dictionary = BODY_BARS[v.id].duplicate()
	for add in [ENGINES[eng_i].bars, WHEELS[whl_i].bars, class_of(c.id).bars]:
		for key in add: out[key] = out[key] + add[key]
	for key in STAT_KEYS: out[key] = clampi(out[key], 1, 10)
	return out

# Turn the bars into driving numbers (bar 5 = the old Go-Kart).
static func stats_from(veh_i: int, b: Dictionary) -> Dictionary:
	var st: Dictionary = VEHICLES[veh_i].stats.duplicate()
	st.maxSpeed = 27.55 + 0.15 * b.speed
	st.accel = 11.0 + 1.3 * b.accel
	st.turn = 1.85 + 0.08 * b.handling
	st.grip = 5.0 + 0.8 * b.handling
	st.drift = 0.82 + 0.04 * b.drift
	st.mass = 0.6 + 0.08 * b.weight
	st.offroad = 0.32 + 0.055 * b.offroad
	return st

static func build_stats(char_i: int, veh_i: int, eng_i: int, whl_i: int) -> Dictionary:
	return stats_from(veh_i, bars(char_i, veh_i, eng_i, whl_i))

static func paint(id: String) -> Dictionary:
	for p in PAINTS:
		if p.id == id: return p
	return PAINTS[0]

static func index_of(list: Array, id: String) -> int:
	for i in list.size():
		if list[i].id == id: return i
	return 0

static func part_icon(kind: String, id: String) -> Texture2D:
	var path := "res://icons/%s-%s.png" % [kind, id]
	return load(path) if ResourceLoader.exists(path) else null

static func portrait(id: String) -> Texture2D:
	var path := "res://icons/%s.jpg" % id
	return load(path) if ResourceLoader.exists(path) else null
