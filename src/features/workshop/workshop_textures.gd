class_name WorkshopTextures
extends RefCounted

static func build_computer_screen_texture(unread_msgs: int, unread_deliv: int) -> ImageTexture:
	var w := 256
	var h := 152
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.09, 0.15))

	# Top taskbar / header bar
	img.fill_rect(Rect2i(0, 0, w, 20), Color(0.09, 0.17, 0.28))
	img.fill_rect(Rect2i(8, 6, 46, 8), Color(0.92, 0.72, 0.16)) # Garage logo bar
	img.fill_rect(Rect2i(62, 7, 36, 6), Color(0.45, 0.65, 0.85))
	img.fill_rect(Rect2i(104, 7, 36, 6), Color(0.32, 0.48, 0.65))

	# Left sidebar (Marketplace / Orders / Offers)
	img.fill_rect(Rect2i(8, 28, 56, 110), Color(0.08, 0.13, 0.21))
	img.fill_rect(Rect2i(14, 36, 44, 10), Color(0.18, 0.46, 0.78))
	img.fill_rect(Rect2i(14, 52, 40, 8), Color(0.24, 0.34, 0.46))
	img.fill_rect(Rect2i(14, 66, 44, 8), Color(0.24, 0.34, 0.46))
	img.fill_rect(Rect2i(14, 80, 36, 8), Color(0.24, 0.34, 0.46))

	# Listing cards grid (2x2)
	var card_colors := [Color(0.12, 0.20, 0.30), Color(0.11, 0.18, 0.28)]
	for row in range(2):
		for col in range(2):
			var cx := 74 + col * 86
			var cy := 28 + row * 56
			img.fill_rect(Rect2i(cx, cy, 80, 48), card_colors[(row + col) % 2])
			# Thumbnail block
			img.fill_rect(Rect2i(cx + 5, cy + 5, 70, 22), Color(0.18, 0.34, 0.50))
			# Accent car bar inside thumbnail
			var bar_col := Color(0.82, 0.24, 0.22) if (row == 0 and col == 0) else (Color(0.25, 0.58, 0.88) if (row == 0) else Color(0.32, 0.70, 0.44))
			img.fill_rect(Rect2i(cx + 18, cy + 12, 44, 9), bar_col)
			# Title + price lines
			img.fill_rect(Rect2i(cx + 5, cy + 31, 48, 5), Color(0.75, 0.82, 0.90))
			img.fill_rect(Rect2i(cx + 5, cy + 39, 30, 5), Color(0.95, 0.78, 0.22))

	# Notification badges (top-right) when unread messages or deliveries exist
	if unread_msgs > 0 or unread_deliv > 0:
		var badge_col := Color(1.0, 0.36, 0.22) if unread_msgs > 0 else Color(1.0, 0.74, 0.16)
		img.fill_rect(Rect2i(w - 58, 2, 54, 16), badge_col)
		img.fill_rect(Rect2i(w - 50, 6, 12, 8), Color(1.0, 0.98, 0.92))
		img.fill_rect(Rect2i(w - 32, 8, 20, 4), Color(1.0, 0.98, 0.92))
		# Outer alert border glow on header bottom
		img.fill_rect(Rect2i(0, 19, w, 2), badge_col)
		if unread_msgs > 0 and unread_deliv > 0:
			# Second badge pill for deliveries
			img.fill_rect(Rect2i(w - 86, 2, 24, 16), Color(1.0, 0.74, 0.16))
			img.fill_rect(Rect2i(w - 80, 6, 12, 8), Color(0.12, 0.10, 0.06))

	return ImageTexture.create_from_image(img)

