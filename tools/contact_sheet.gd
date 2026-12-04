## contact_sheet.gd
## Puts several images side by side in one PNG (for checking renders quickly).
##   godot --headless -s tools/contact_sheet.gd -- out.png columns height in1.png in2.png ...
## Each image is scaled to `height` pixels high, keeping its shape.
extends SceneTree


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = a[0]
	var cols: int = int(a[1])
	var h: int = int(a[2])
	var imgs: Array[Image] = []
	var w: int = 0
	for i: int in range(3, a.size()):
		var img := Image.load_from_file(a[i])
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		img.resize(maxi(1, img.get_width() * h / img.get_height()), h, Image.INTERPOLATE_BILINEAR)
		w = maxi(w, img.get_width())
		imgs.append(img)
	var rows: int = ceili(imgs.size() / float(cols))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(1, 1, 1))
	for i: int in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, imgs[i].get_size()), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(out)
	print("SHEET ", out, " ", sheet.get_size())
	quit()
