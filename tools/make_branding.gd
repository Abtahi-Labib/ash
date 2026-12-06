## make_branding.gd
## Draws Ash's logo with code (no image editor needed) and saves:
##   icon.png                                  1024² app icon (project icon, Windows .exe)
##   assets/ui/branding/splash.png             1920×1080 start screen (boot splash + loading screen)
##   assets/ui/branding/android_fg.png         432² adaptive icon foreground (transparent)
##   assets/ui/branding/android_bg.png         432² adaptive icon background
##   assets/ui/branding/android_mono.png       432² monochrome (themed) icon
##   assets/ui/branding/icon_192.png           192² old-style Android launcher icon
## The logo: a sunset sun inside an ink-brush circle (ensō), a katana crossing
## it, a few sakura petals. Needs a real window (it renders), so run WITHOUT --headless:
##   godot --path . -s tools/make_branding.gd
extends SceneTree

const OUT_DIR: String = "res://assets/ui/branding/"
const INK := Color("#0c0706")
const SUN_IN := Color("#ffb05a")
const SUN_OUT := Color("#c8321e")
const BG_TOP := Color("#f4e9d6")      # rice paper
const BG_BOTTOM := Color("#e3cfb2")
const PETAL := Color("#f6b9c6")
const PAPER := Color("#f3e6d6")
const SEAL := Color("#b3221a")

var _jobs: Array[Dictionary] = []
var _frame: int = 0
var _vp: SubViewport
var _job: Dictionary
var _title_font: SystemFont
var _seal_font: SystemFont
var _sub_font: SystemFont


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_title_font = _sysfont(["Georgia", "Times New Roman", "serif"], 700)
	_sub_font = _sysfont(["Georgia", "serif"], 400)
	_seal_font = _sysfont(["Yu Gothic", "Yu Gothic UI", "MS Gothic", "sans-serif"], 700)
	_jobs = [
		{"path": "res://icon.png", "size": Vector2i(1024, 1024), "kind": "icon"},
		{"path": OUT_DIR + "splash.png", "size": Vector2i(1920, 1080), "kind": "splash"},
		{"path": OUT_DIR + "android_fg.png", "size": Vector2i(432, 432), "kind": "fg"},
		{"path": OUT_DIR + "android_bg.png", "size": Vector2i(432, 432), "kind": "bg"},
		{"path": OUT_DIR + "android_mono.png", "size": Vector2i(432, 432), "kind": "mono"},
	]
	_next_job()


static func _sysfont(names: Array, weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


func _next_job() -> void:
	if _vp != null:
		_vp.queue_free()
		_vp = null
	if _jobs.is_empty():
		# The small legacy launcher icon is the big icon scaled down.
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://icon.png"))
		img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + "icon_192.png"))
		print("BRANDING saved icon_192.png")
		quit()
		return
	_job = _jobs.pop_front()
	_vp = SubViewport.new()
	_vp.size = _job["size"]
	_vp.transparent_bg = _job["kind"] in ["fg", "mono"]
	_vp.msaa_2d = Viewport.MSAA_8X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var canvas := Node2D.new()
	_vp.add_child(canvas)
	canvas.draw.connect(_draw_job.bind(canvas))
	canvas.queue_redraw()
	_frame = 0


func _process(_d: float) -> bool:
	if _vp == null:
		return false
	_frame += 1
	if _frame == 4:
		var img: Image = _vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(_job["path"]))
		print("BRANDING saved ", _job["path"], " ", img.get_size())
		_next_job()
	return false


# ------------------------------------------------------------------ compositions

func _draw_job(c: Node2D) -> void:
	var size := Vector2(_job["size"])
	match _job["kind"]:
		"icon":
			_background(c, size)
			_mist(c, size, 0.62)
			_symbol(c, size * 0.5, 410.0, false, true)
		"splash":
			_background(c, size)
			_mist(c, size, 0.7)
			_symbol(c, Vector2(960, 430), 285.0, false, true)
			_title(c, Vector2(960, 880))
		"fg":
			_symbol(c, size * 0.5, 138.0, false, true)       # inside the 66 % safe circle
		"bg":
			_background(c, size)
		"mono":
			_symbol(c, size * 0.5, 138.0, true, false)


func _background(c: Node2D, size: Vector2) -> void:
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOTTOM, BG_BOTTOM]))


## Paper texture: faint fibres and darker, aged edges.
func _mist(c: Node2D, size: Vector2, _from: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 260:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var d := Vector2.from_angle(rng.randf() * TAU) * size.x * rng.randf_range(0.01, 0.04)
		c.draw_line(p, p + d, Color(0.45, 0.3, 0.18, 0.05), 1.5, true)
	for i: int in 70:   # many faint steps = a smooth darkening toward the edges
		var m: float = size.x * 0.0032 * i
		var col := Color(0.35, 0.2, 0.1, 0.0065)
		c.draw_rect(Rect2(0, 0, size.x, m), col)
		c.draw_rect(Rect2(0, size.y - m, size.x, m), col)
		c.draw_rect(Rect2(0, 0, m, size.y), col)
		c.draw_rect(Rect2(size.x - m, 0, m, size.y), col)


## The logo. r = radius of the brush circle.
func _symbol(c: Node2D, center: Vector2, r: float, mono: bool, petals: bool) -> void:
	var ink: Color = Color.WHITE if mono else INK
	if not mono:
		_sun(c, center + Vector2(0, -r * 0.04), r * 0.74)
	_enso(c, center, r, ink, mono)
	_katana(c, center, r, ink, mono)
	if petals and not mono:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i: int in 7:
			var a: float = -0.9 + i * 0.42 + rng.randf_range(-0.15, 0.15)
			var d: float = r * rng.randf_range(0.78, 1.18)
			var p: Vector2 = center + Vector2(cos(a), sin(a)) * d + Vector2(r * 0.15, -r * 0.1)
			_petal(c, p, r * rng.randf_range(0.045, 0.075), rng.randf() * TAU)


## Radial gradient sun (many filled circles from the edge inward).
func _sun(c: Node2D, center: Vector2, radius: float) -> void:
	var steps: int = 64
	for i: int in steps:
		var t: float = float(i) / steps
		var col: Color = SUN_OUT.lerp(SUN_IN, pow(t, 1.6))
		c.draw_circle(center, radius * (1.0 - t * 0.92), col)
	# soft glow ring outside
	for i: int in 10:
		c.draw_arc(center, radius + i * radius * 0.015, 0, TAU, 96, Color(0.85, 0.3, 0.15, 0.035 - i * 0.003),
			radius * 0.02)


## Ink-brush circle: thick where the brush lands, tapering to a dry, broken tail.
func _enso(c: Node2D, center: Vector2, r: float, ink: Color, mono: bool) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 6.0
	var a0: float = PI * 0.62
	var span: float = TAU * 0.9
	var n: int = 260
	var w0: float = r * 0.16
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i: int in n + 1:
		var t: float = float(i) / n
		var a: float = a0 + span * t
		var w: float = w0 * (0.55 + 0.45 * sin(PI * minf(t * 1.6, 1.0))) * (1.0 - 0.72 * t)
		var wob: float = noise.get_noise_1d(t * 3.0) * r * 0.012
		var dir := Vector2(cos(a), sin(a))
		outer.append(center + dir * (r + w * 0.5 + wob + noise.get_noise_1d(t * 40.0 + 5.0) * w * 0.12))
		inner.append(center + dir * (r - w * 0.5 + wob + noise.get_noise_1d(t * 40.0 + 9.0) * w * 0.12))
	inner.reverse()
	var poly := outer + inner
	c.draw_colored_polygon(poly, ink)
	# Dry-brush bristle streaks along the tail.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k: int in 9:
		var off: float = rng.randf_range(-0.5, 0.5) * w0 * 0.35
		var start: float = rng.randf_range(0.7, 0.86)
		var end: float = start + rng.randf_range(0.06, 0.16)
		var pts := PackedVector2Array()
		for i: int in 24:
			var t: float = lerpf(start, minf(end, 0.995), float(i) / 23.0)
			var a: float = a0 + span * t
			pts.append(center + Vector2(cos(a), sin(a)) * (r + off))
		c.draw_polyline(pts, ink, r * rng.randf_range(0.006, 0.014), true)
	# Ink splashes where the brush landed.
	if not mono:
		for k: int in 6:
			var a: float = a0 - rng.randf_range(0.05, 0.3)
			var d: float = r + rng.randf_range(-0.1, 0.12) * r
			c.draw_circle(center + Vector2(cos(a), sin(a)) * d, r * rng.randf_range(0.006, 0.02), ink)


## Katana silhouette crossing the circle: handle bottom-left, curved blade to the top-right.
func _katana(c: Node2D, center: Vector2, r: float, ink: Color, mono: bool) -> void:
	var dir := Vector2(1, -0.78).normalized()
	var nrm := Vector2(dir.y, -dir.x) * -1.0     # points "up-left" (blade back side)
	var butt: Vector2 = center - dir * r * 1.12
	var guard: Vector2 = center - dir * r * 0.62
	var tip: Vector2 = center + dir * r * 1.22
	# Handle with a diamond wrap.
	var hw: float = r * 0.042
	c.draw_colored_polygon(PackedVector2Array([butt + nrm * hw, guard + nrm * hw, guard - nrm * hw, butt - nrm * hw]), ink)
	if not mono:
		var wrap := Color("#7a1e16")
		for i: int in 7:
			var p: Vector2 = butt.lerp(guard, (i + 0.5) / 7.0)
			var s: float = hw * 0.7
			c.draw_colored_polygon(PackedVector2Array([p - dir * s * 0.9, p + nrm * s, p + dir * s * 0.9, p - nrm * s]), wrap)
		c.draw_circle(butt, hw * 1.05, Color("#8a6a2a"))   # pommel cap
	# Tsuba (guard).
	var gr: float = r * 0.085
	var tsuba := PackedVector2Array()
	for i: int in 40:
		var a: float = TAU * i / 40.0
		tsuba.append(guard + nrm * cos(a) * gr + dir * sin(a) * gr * 0.32)
	c.draw_colored_polygon(tsuba, ink if mono else Color("#2b1d10"))
	if not mono:
		var rim := tsuba.duplicate()
		rim.append(tsuba[0])
		c.draw_polyline(rim, Color("#a9822f"), r * 0.008, true)
	# Curved blade (sori): back edge and cutting edge meet at the tip.
	var back := PackedVector2Array()
	var edge := PackedVector2Array()
	var n: int = 40
	for i: int in n + 1:
		var t: float = float(i) / n
		var p: Vector2 = guard.lerp(tip, t) + nrm * sin(PI * t) * r * 0.06
		var w: float = r * 0.034 * (1.0 - pow(t, 6.0)) + r * 0.002
		back.append(p + nrm * w * 0.5)
		edge.append(p - nrm * w * 0.5)
	edge.reverse()
	c.draw_colored_polygon(back + edge, ink)
	if not mono:
		# Thin bright line along the cutting edge (catches the light).
		var shine := PackedVector2Array()
		for i: int in n:
			var t: float = float(i) / n
			var p: Vector2 = guard.lerp(tip, t) + nrm * sin(PI * t) * r * 0.06
			var w: float = r * 0.034 * (1.0 - pow(t, 6.0))
			shine.append(p - nrm * w * 0.35)
		c.draw_polyline(shine, Color(1.0, 0.93, 0.85, 0.85), r * 0.006, true)


func _petal(c: Node2D, p: Vector2, s: float, rot: float) -> void:
	var pts := PackedVector2Array()
	for i: int in 24:
		var a: float = TAU * i / 24.0
		var rr: float = s * (0.62 + 0.38 * cos(a))   # teardrop
		var notch: float = 1.0 - 0.35 * exp(-pow((a - 0.0) / 0.25, 2.0)) - 0.35 * exp(-pow((a - TAU) / 0.25, 2.0))
		pts.append(p + Vector2(cos(a) * rr * notch * 1.3, sin(a) * rr * 0.75).rotated(rot))
	c.draw_colored_polygon(pts, PETAL)
	c.draw_line(p, p + Vector2(s * 0.7, 0).rotated(rot), Color("#e58fa3"), s * 0.08, true)


## "ASH", a small subtitle and a red seal stamp with 灰 (ash).
func _title(c: Node2D, base: Vector2) -> void:
	var size: int = 190
	var letters: Array[String] = ["A", "S", "H"]
	var spacing: float = 52.0
	var widths: Array[float] = []
	var total: float = 0.0
	for l: String in letters:
		var w: float = _title_font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		widths.append(w)
		total += w
	total += spacing * (letters.size() - 1)
	var x: float = base.x - total * 0.5
	for i: int in letters.size():
		c.draw_string(_title_font, Vector2(x, base.y), letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
		x += widths[i] + spacing
	var sub: String = "T H E   W A Y   O F   T H E   P A R R Y"
	var sw: float = _sub_font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	c.draw_string(_sub_font, Vector2(base.x - sw * 0.5, base.y + 70), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
		Color("#7a4a3a"))
	# Seal stamp to the right of the title.
	var seal_c := Vector2(base.x + total * 0.5 + 95, base.y - 62)
	var hs: float = 46.0
	c.draw_rect(Rect2(seal_c - Vector2(hs, hs), Vector2(hs, hs) * 2.0), SEAL)
	c.draw_rect(Rect2(seal_c - Vector2(hs - 6, hs - 6), Vector2(hs - 6, hs - 6) * 2.0), Color("#f3e6d6"), false, 3.0)
	var kw: float = _seal_font.get_string_size("灰", HORIZONTAL_ALIGNMENT_LEFT, -1, 62).x
	c.draw_string(_seal_font, seal_c + Vector2(-kw * 0.5, 22), "灰", HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color("#f3e6d6"))
