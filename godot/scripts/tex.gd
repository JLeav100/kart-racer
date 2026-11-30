# Small procedural textures (road, curbs, walls, banners), drawn into Images at load time.
class_name Tex
extends RefCounted

static func make(img: Image, repeat := true) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _noise(img: Image, n: int, alpha: float, seed: int, size := 2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var w := img.get_width()
	var h := img.get_height()
	for i in n:
		var v := (rng.randi_range(0, 30) - 15) / 255.0
		var c := Color(0.5 + v, 0.5 + v, 0.5 + v)
		var x := rng.randi_range(0, w - size)
		var y := rng.randi_range(0, h - size)
		for dx in size:
			for dy in size:
				var o := img.get_pixel(x + dx, y + dy)
				img.set_pixel(x + dx, y + dy, o.lerp(c, alpha))

static func road(style: Dictionary) -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(style.road))
	if style.get("planks", false):
		var dark := Color(0, 0, 0, 0.28)
		for x in range(0, w, 32):
			img.fill_rect(Rect2i(x, 0, 3, h), Color(style.road).lerp(Color.BLACK, 0.28))
		for x in range(0, w, 32):
			img.fill_rect(Rect2i(x, (x * 7) % h, 32, 3), Color(style.road).lerp(Color.BLACK, 0.28))
	_noise(img, 2500, 0.14, 3)
	var line = style.get("roadLine")
	if line != null:
		var lc := Color(line)
		img.fill_rect(Rect2i(4, 0, 5, h), lc)
		img.fill_rect(Rect2i(w - 9, 0, 5, h), lc)
		if not style.get("planks", false):
			img.fill_rect(Rect2i(w / 2 - 3, 0, 6, int(h * 0.45)), lc)
	return make(img)

static func curb(style: Dictionary) -> ImageTexture:
	var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 0, 16, 32), Color(style.curbA))
	img.fill_rect(Rect2i(0, 32, 16, 32), Color(style.curbB))
	return make(img)

static func wall(style: Dictionary) -> ImageTexture:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(style.wallA))
	img.fill_rect(Rect2i(0, 0, 32, 32), Color(style.wallB))
	img.fill_rect(Rect2i(0, 28, 64, 4), Color(style.wallA).lerp(Color.BLACK, 0.25))
	return make(img)

static func interior_wall(style: Dictionary) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var base := Color(style.wall)
	img.fill(base)
	var stripe := base.lerp(Color("#ffd278"), 0.18) if style.get("warmStripe", false) else base.lerp(Color.BLACK, style.get("stripeDark", 0.2))
	for x in range(0, 64, 16):
		img.fill_rect(Rect2i(x, 0, 6, 64), stripe)
	img.fill_rect(Rect2i(0, 56, 64, 8), Color(style.trim))
	return make(img)

static func checker() -> ImageTexture:
	var img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	for x in 8:
		for y in 2:
			img.fill_rect(Rect2i(x * 16, y * 16, 16, 16), Color("#111111") if (x + y) % 2 else Color.WHITE)
	return make(img)

static func boost_pad() -> ImageTexture:
	var w := 128
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#1a1030"))
	for i in 4:
		var y0 := 8 + i * 45
		var col := Color("#3ee8ff") if i % 2 else Color("#ffe14a")
		# a chevron pointing forward (up in the texture)
		for yy in 45:
			var t := yy / 44.0
			var half_outer := 12 + (w / 2.0 - 12) * (1.0 - t)
			for xx in w:
				var dx: float = abs(xx - w / 2.0)
				var inner := (w / 2.0 - 36) * (1.0 - t) - 22 * (1.0 - t)
				if dx <= (w / 2.0 - 12) * t and dx >= (w / 2.0 - 12) * t - 26:
					if y0 + yy < h: img.set_pixel(xx, y0 + yy, col)
	# the glowing gold frame from the approved boost pad art
	for y in h:
		for x in w:
			if x < 6 or x >= w - 6 or y < 6 or y >= h - 6: img.set_pixel(x, y, Color("#ffcf5a"))
	return make(img)

static func oil() -> ImageTexture:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var blobs = [[64, 64, 46], [30, 50, 22], [96, 78, 24], [70, 26, 18], [44, 98, 18]]
	for y in s:
		for x in s:
			var inside := false
			for b in blobs:
				if Vector2(x - b[0], y - b[1]).length() < b[2]:
					inside = true
					break
			if not inside: continue
			var c := Color("#0d0a14")
			# rainbow sheen ellipse
			var ex := (x - 58) * cos(0.6) + (y - 56) * sin(0.6)
			var ey := -(x - 58) * sin(0.6) + (y - 56) * cos(0.6)
			if (ex * ex) / 900.0 + (ey * ey) / 196.0 < 1.0:
				var t := clampf((x + y - 60) / 140.0, 0, 1)
				var g := Gradient.new()
				g.set_color(0, Color(0.35, 0.27, 1.0))
				g.set_color(1, Color(1.0, 0.24, 0.7))
				g.add_point(0.35, Color(0.16, 0.86, 0.78))
				g.add_point(0.65, Color(1.0, 0.86, 0.24))
				c = c.lerp(g.sample(t), 0.5)
			if Vector2(x - 48, y - 44).length() < 5: c = c.lerp(Color.WHITE, 0.5)
			img.set_pixel(x, y, c)
	return make(img, false)

static func banner(text: String, bg: Color, fg: Color) -> Texture2D:
	# drawn with a SubViewport-free approach: a Label3D is used instead (see track_builder.gd)
	return null
