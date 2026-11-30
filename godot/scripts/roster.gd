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

static func portrait(id: String) -> Texture2D:
	var path := "res://icons/%s.jpg" % id
	return load(path) if ResourceLoader.exists(path) else null
