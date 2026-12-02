## generate_arena_textures.gd
## Draws the PLACEHOLDER textures for the sakura arena with code (no art tools):
## petal, blossom cluster (tree canopy cards), mist puff, light shaft, glow,
## clan crest (mon), waterfall streaks. Saved as PNGs in assets/arena/textures/.
## Replace any of them with real art later — same file names.
##
##   godot --headless --path . -s tools/generate_arena_textures.gd
extends SceneTree

const OUT: String = "res://assets/arena/textures/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save(_petal(64), "petal.png")
	_save(_blossom_cluster(256, 11), "blossom_cluster.png")
	_save(_blossom_cluster(256, 29, true), "blossom_cluster_dense.png")
	_save(_atlas(_blossom_cluster(256, 11), _blossom_cluster(256, 29, true)), "blossom_atlas.png")
	_save(_mist(256, 128), "mist.png")
	_save(_shaft(64, 256), "light_shaft.png")
	_save(_glow(64), "glow.png")
	_save(_crest(256), "crest.png")
	# Clan crests (mon) for customisation: sakura is crest.png above.
	_save(_crest_tomoe(256), "crest_tomoe.png")
	_save(_crest_bishi(256), "crest_bishi.png")
	_save(_crest_kikyo(256), "crest_kikyo.png")
	_save(_waterfall(64, 256), "waterfall.png")
	print("generate_arena_textures: done")
	quit(0)


func _save(img: Image, file: String) -> void:
	var err: Error = img.save_png(OUT + file)
	print("  ", file, " -> ", error_string(err))


# ------------------------------------------------------------------ shapes

## Is (x, y) in -1..1 space inside a sakura petal pointing up (+y)?
## Returns soft coverage 0..1.
static func petal_cover(x: float, y: float) -> float:
	# Teardrop: narrow at the base (y=-1), round at the top, with a notch.
	var t: float = (y + 1.0) * 0.5                 # 0 at base, 1 at tip
	var half_w: float = 0.62 * sin(clampf(t, 0.0, 1.0) * PI * 0.85 + 0.05)
	var d: float = absf(x) - half_w
	var cover: float = clampf(-d * 12.0, 0.0, 1.0) * clampf((1.0 - absf(y)) * 10.0, 0.0, 1.0)
	# The little notch at the tip of a sakura petal.
	if y > 0.72 and absf(x) < (y - 0.72) * 0.9:
		cover = 0.0
	return cover


static func _petal(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var x: float = px / float(size - 1) * 2.0 - 1.0
			var y: float = 1.0 - py / float(size - 1) * 2.0
			var c: float = petal_cover(x, y)
			var tone: float = 0.85 + 0.15 * (y * 0.5 + 0.5)
			img.set_pixel(px, py, Color(1.0 * tone, 0.78 * tone, 0.84 * tone, c))
	return img


## A cluster of 5-petal blossoms and loose petals, for canopy cards.
static func _blossom_cluster(size: int, seed_value: int, dense: bool = false) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count: int = 120 if dense else 70
	for i: int in count:
		# Keep blossoms inside a rough round cluster so card edges are invisible.
		var ang: float = rng.randf() * TAU
		var rad: float = sqrt(rng.randf()) * size * 0.42
		var cx: float = size * 0.5 + cos(ang) * rad
		var cy: float = size * 0.5 + sin(ang) * rad
		var flower_r: float = rng.randf_range(9.0, 17.0)
		var pink := Color(1.0, rng.randf_range(0.62, 0.86), rng.randf_range(0.74, 0.9))
		if rng.randf() < 0.25:
			pink = Color(0.95, 0.52, 0.66)   # a few deeper pink blossoms
		var rot: float = rng.randf() * TAU
		_draw_flower(img, cx, cy, flower_r, rot, pink)
	return img


static func _draw_flower(img: Image, cx: float, cy: float, r: float, rot: float, col: Color) -> void:
	var size: int = img.get_width()
	var x0: int = maxi(int(cx - r) - 1, 0)
	var x1: int = mini(int(cx + r) + 1, size - 1)
	var y0: int = maxi(int(cy - r) - 1, 0)
	var y1: int = mini(int(cy + r) + 1, size - 1)
	for py: int in range(y0, y1 + 1):
		for px: int in range(x0, x1 + 1):
			var dx: float = (px - cx) / r
			var dy: float = (py - cy) / r
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > 1.0:
				continue
			var a: float = atan2(dy, dx) - rot
			# 5 petals: radius varies with angle; notch between petals.
			var lobe: float = 0.55 + 0.45 * absf(cos(a * 2.5))
			var cover: float = clampf((lobe - dist) * 8.0, 0.0, 1.0)
			if cover <= 0.0:
				continue
			var c: Color = col
			if dist < 0.22:
				c = Color(0.95, 0.4, 0.5).lerp(col, dist / 0.22)  # darker centre
			c = c.darkened(dist * 0.12)
			var old: Color = img.get_pixel(px, py)
			var out_a: float = cover + old.a * (1.0 - cover)
			var blended: Color = old.lerp(c, cover)
			blended.a = out_a
			img.set_pixel(px, py, blended)


## Two images side by side (tree cards use the left or right half).
static func _atlas(a: Image, b: Image) -> Image:
	var img := Image.create(a.get_width() * 2, a.get_height(), false, Image.FORMAT_RGBA8)
	img.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
	img.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width(), 0))
	return img


static func _mist(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	for py: int in h:
		for px: int in w:
			var u: float = px / float(w - 1) * 2.0 - 1.0
			var v: float = py / float(h - 1) * 2.0 - 1.0
			var fall: float = clampf(1.0 - (u * u + v * v * 1.3), 0.0, 1.0)
			var n: float = noise.get_noise_2d(px, py * 1.6) * 0.5 + 0.5
			img.set_pixel(px, py, Color(1, 1, 1, clampf(fall * fall * (0.4 + n * 0.9), 0.0, 1.0)))
	return img


static func _shaft(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py: int in h:
		for px: int in w:
			var u: float = px / float(w - 1) * 2.0 - 1.0
			var v: float = py / float(h - 1)                 # 0 top (sun) .. 1 bottom
			var side: float = clampf(1.0 - absf(u), 0.0, 1.0)
			var a: float = side * side * (1.0 - v) * (0.25 + 0.75 * sin(v * PI))
			img.set_pixel(px, py, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return img


static func _glow(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var u: float = px / float(size - 1) * 2.0 - 1.0
			var v: float = py / float(size - 1) * 2.0 - 1.0
			var d: float = clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0)
			img.set_pixel(px, py, Color(1, 1, 1, d * d))
	return img


## Clan crest (mon): a ring around a 5-petal sakura flower, white on clear.
static func _crest(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var x: float = px / float(size - 1) * 2.0 - 1.0
			var y: float = py / float(size - 1) * 2.0 - 1.0
			var r: float = sqrt(x * x + y * y)
			var ring: float = clampf((0.06 - absf(r - 0.86)) * 60.0, 0.0, 1.0)
			var a: float = atan2(y, x) + PI / 2.0
			var lobe: float = 0.45 + 0.27 * pow(absf(cos(a * 2.5)), 0.6)
			var flower: float = clampf((lobe - r) * 40.0, 0.0, 1.0)
			# Small notch at each petal tip and a hollow centre dot.
			if absf(sin(a * 2.5)) < 0.08 and r > 0.55:
				flower = 0.0
			if r < 0.1 and r > 0.05:
				flower = 0.0
			img.set_pixel(px, py, Color(1, 1, 1, maxf(ring, flower)))
	return img


## Mitsu-tomoe: three comma shapes swirling inside a ring.
static func _crest_tomoe(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var x: float = px / float(size - 1) * 2.0 - 1.0
			var y: float = py / float(size - 1) * 2.0 - 1.0
			var r: float = sqrt(x * x + y * y)
			var a: float = clampf((0.06 - absf(r - 0.86)) * 60.0, 0.0, 1.0)
			for k: int in 3:
				var ang: float = k * TAU / 3.0
				# Comma head: a disc; tail: a spiral arc that thins out.
				var hx: float = cos(ang) * 0.32
				var hy: float = sin(ang) * 0.32
				var head: float = clampf((0.2 - sqrt((x - hx) * (x - hx) + (y - hy) * (y - hy))) * 60.0, 0.0, 1.0)
				var pa: float = wrapf(atan2(y, x) - ang, 0.0, TAU)
				var tail_r: float = 0.32 + pa * 0.13
				var tail_w: float = 0.2 * (1.0 - pa / 2.3)
				var tail: float = 0.0
				if pa < 2.3:
					tail = clampf((tail_w - absf(r - tail_r)) * 60.0, 0.0, 1.0)
				a = maxf(a, maxf(head, tail))
			img.set_pixel(px, py, Color(1, 1, 1, a))
	return img


## Takeda-bishi: four diamonds forming a larger diamond.
static func _crest_bishi(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var x: float = px / float(size - 1) * 2.0 - 1.0
			var y: float = py / float(size - 1) * 2.0 - 1.0
			var a: float = 0.0
			for c: Vector2 in [Vector2(0, -0.42), Vector2(0, 0.42), Vector2(-0.42, 0), Vector2(0.42, 0)]:
				var d: float = absf(x - c.x) + absf(y - c.y)
				a = maxf(a, clampf((0.36 - d) * 50.0, 0.0, 1.0))
			img.set_pixel(px, py, Color(1, 1, 1, a))
	return img


## Kikyo (bellflower): five pointed petals with a star centre, inside a ring.
static func _crest_kikyo(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for py: int in size:
		for px: int in size:
			var x: float = px / float(size - 1) * 2.0 - 1.0
			var y: float = py / float(size - 1) * 2.0 - 1.0
			var r: float = sqrt(x * x + y * y)
			var ang: float = atan2(y, x) + PI / 2.0
			var petal: float = 0.42 + 0.3 * pow(absf(cos(ang * 2.5)), 3.0)
			var flower: float = clampf((petal - r) * 40.0, 0.0, 1.0)
			var star: float = clampf((0.14 + 0.08 * cos(ang * 5.0) - r) * 50.0, 0.0, 1.0)
			var ring: float = clampf((0.05 - absf(r - 0.88)) * 60.0, 0.0, 1.0)
			# Hollow inside each petal (outline look) except the star.
			var inner: float = clampf((petal * 0.72 - r) * 40.0, 0.0, 1.0)
			var a: float = maxf(maxf(flower - inner * 0.85, star), ring)
			img.set_pixel(px, py, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return img


static func _waterfall(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	for py: int in h:
		for px: int in w:
			var streak: float = noise.get_noise_2d(px * 3.0, py * 0.15) * 0.5 + 0.5
			var edge: float = clampf(1.0 - absf(px / float(w - 1) * 2.0 - 1.0), 0.0, 1.0)
			img.set_pixel(px, py, Color(0.92, 0.96, 1.0, clampf(streak * 1.3 * sqrt(edge), 0.0, 1.0)))
	return img
