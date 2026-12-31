class_name ShippingBoxBuilder
extends RefCounted

static func make_cardboard_texture() -> Texture2D:
	var w := 128
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var rib := sin(float(y) * 0.65) * 0.045
		for x in range(w):
			var speck := randf_range(-0.025, 0.025)
			var c := Color(
				clampf(0.62 + rib + speck, 0.0, 1.0),
				clampf(0.46 + rib * 0.8 + speck, 0.0, 1.0),
				clampf(0.28 + rib * 0.6 + speck, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

static func make_shipping_label_texture() -> Texture2D:
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.94, 0.90, 1.0))
	# Red fragile banner along top
	for y in range(8, 34):
		for x in range(8, w - 8):
			img.set_pixel(x, y, Color(0.84, 0.18, 0.14, 1.0))
	# Dark border
	for x in range(w):
		for t in range(4):
			img.set_pixel(x, t, Color(0.18, 0.16, 0.15, 1.0))
			img.set_pixel(x, h - 1 - t, Color(0.18, 0.16, 0.15, 1.0))
	for y in range(h):
		for t in range(4):
			img.set_pixel(t, y, Color(0.18, 0.16, 0.15, 1.0))
			img.set_pixel(w - 1 - t, y, Color(0.18, 0.16, 0.15, 1.0))
	# Address-line placeholders
	for row_y in [48, 60, 72]:
		var line_w := 160 if row_y == 48 else (128 if row_y == 60 else 182)
		for y in range(row_y, row_y + 5):
			for x in range(18, 18 + line_w):
				img.set_pixel(x, y, Color(0.22, 0.24, 0.28, 1.0))
	# Barcode stripes along bottom
	var bx := 18
	while bx < w - 20:
		var bw := 2 if (bx % 5 == 0) else 4
		for y in range(86, 114):
			for dx in range(bw):
				if bx + dx < w - 20:
					img.set_pixel(bx + dx, y, Color(0.10, 0.10, 0.12, 1.0))
		bx += bw + (3 if (bx % 7 == 0) else 5)
	return ImageTexture.create_from_image(img)

static func add_box_panel(parent: Node3D, p_size: Vector3, p_pos: Vector3, p_mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = p_size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = p_mat
	mi.position = p_pos
	parent.add_child(mi)
	return mi

