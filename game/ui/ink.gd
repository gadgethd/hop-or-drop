extends Control

## Shared chart lettering, hand-drawn radio glyphs and tactile controls.
const HEAVY = preload("res://fonts/InterDisplay-Black.ttf")
const BOLD = preload("res://fonts/InterDisplay-Bold.ttf")
const TEXT = preload("res://fonts/Inter-SemiBold.ttf")
const MONO = preload("res://fonts/SourceCodePro-Bold.otf")
const INK = Color("091b29")
const DEEP = Color("061421")
const FACE = Color("112b3c")
const RAISED = Color("193a4a")
const LINE = Color("355563")
const PAPER = Color("fff1ce")
const WHITE = Color("fff9e9")
const MIST = Color("a7bfc5")
const MINT = Color("66f0c5")
const MOSS = Color("124b45")
const HONEY = Color("ffbc60")
const RED = Color("ff6b60")
const VIOLET = Color("c5a1ff")
const CLEAR = Color(0, 0, 0, 0)
var host
var regions := []
var _boxes := {}
var _textures := {}


func col(c: Color, opacity: float) -> Color:
	return Color(c, clampf(opacity, 0, 1))


func texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load("res://art/" + file + ".png")
	return _textures[file]


func sprite(file: String, p: Vector2, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(texture(file), Rect2(p - Vector2.ONE * side * .5, Vector2.ONE * side), false, tint)


func panel(r: Rect2, fill: Color, radius := 16, edge := CLEAR, width := 0) -> void:
	if radius <= 0:
		draw_rect(r, fill)
		if width:
			draw_rect(r, edge, false, width)
		return
	# Re-use shapes across frames. Animated colour is handled via modulate
	# or circles, rather than allocating per-particle resources.
	var key := Vector4i(fill.to_rgba32(), radius, edge.to_rgba32(), width)
	if not _boxes.has(key):
		var b := StyleBoxFlat.new()
		b.bg_color = fill
		b.set_corner_radius_all(radius)
		b.corner_detail = 8
		b.set_border_width_all(width)
		b.border_color = edge
		b.anti_aliasing = true
		if _boxes.size() > 128:
			_boxes.clear()
		_boxes[key] = b
	draw_style_box(_boxes[key], r)


func band(r: Rect2, start: Color, end: Color, horizontal := false) -> void:
	var points := PackedVector2Array(
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	)
	var colours := PackedColorArray([start, end if horizontal else start, end, start if horizontal else end])
	draw_polygon(points, colours)


func glow(p: Vector2, radius: float, c: Color, strength := .5) -> void:
	for i in 6:
		draw_circle(p, radius * (1 - i * .135), col(c, strength * (.04 + i * .045)))


func stroke(pts, c: Color, w := 3.0) -> void:
	if pts.size() >= 2:
		draw_polyline(PackedVector2Array(pts), c, w, true)


func poly(pts, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), c)


func ring(p: Vector2, r: float, c: Color, w := 3.0, start := 0.0, end := TAU) -> void:
	draw_arc(p, r, start, end, clampi(ceilf(r * (end - start) / 5.6), 8, 80), c, w, true)


func text_width(s: String, font: Font, px: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func txt(
	s: String, x: float, y: float, px: int, tint := WHITE, font: Font = TEXT, align := 0, max_w := 0.0
) -> void:
	# Anchor text at its optical centre. Alignment 0 left, 1 middle, 2 right.
	var w := text_width(s, font, px)
	if max_w > 0 and w > max_w:
		px = maxi(12, floori(px * max_w / w))
		w = text_width(s, font, px)
	var p := Vector2(
		roundf(x - w * align * .5), roundf(y + (font.get_ascent(px) - font.get_descent(px)) * .5)
	)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func lines_for(s: String, w: float, px: int, font: Font = TEXT) -> Array:
	var lines := []
	for paragraph in s.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var trial := line + " " + word if line else word
			if line and text_width(trial, font, px) > w:
				lines.append(line)
				line = word
			else:
				line = trial
		lines.append(line)
	return lines


func paragraph(
	s: String,
	x: float,
	y: float,
	w: float,
	px: int,
	tint := WHITE,
	font: Font = TEXT,
	centered := false,
	max_lines := 3
) -> float:
	var lines := lines_for(s, w, px, font)
	while lines.size() > max_lines and px > 15:
		px -= 1
		lines = lines_for(s, w, px, font)
	var line_h := roundi(px * 1.25)
	for line in lines:
		txt(line, x, y, px, tint, font, 1 if centered else 0, w)
		y += line_h
	return y


func register(id: String, rect: Rect2) -> void:
	regions.append([id, rect])


func hit(p: Vector2) -> String:
	for i in range(regions.size() - 1, -1, -1):
		if regions[i][1].has_point(p):
			return regions[i][0]
	return ""


func button(
	id: String, r: Rect2, caption: String, symbol := "", mode := "dark", enabled := true, px := 29
) -> void:
	var held: bool = host.press == id and enabled
	var f := RAISED
	var border := LINE
	var shade := DEEP
	var fg := WHITE
	var edge := 2
	match mode:
		"primary":
			f = MINT
			border = Color("aafce3")
			shade = Color("1b8e7d")
			fg = INK
		"amber":
			f = HONEY
			border = Color("ffdb90")
			shade = Color("b45b30")
			fg = INK
		"danger":
			f = Color("4a2531")
			border = Color("9b4b52")
			fg = RED
		"light":
			f = PAPER
			border = WHITE
			shade = Color("baa57a")
			fg = INK
		"flat":
			f = FACE
			edge = 0
	if not enabled:
		f = Color("162c3a")
		fg = Color("76919c")
		border = Color("28424f")
		shade = DEEP
	if enabled:
		register(id, r)
	var depth := 5.0 if mode in ["primary", "amber", "light"] else 3.0
	panel(r, shade, 20)
	r.size.y -= depth
	if held:
		r.position.y += depth
		f = f.darkened(.12)
	panel(r, f, 20, border, edge)
	var p := r.get_center()
	if caption.is_empty():
		glyph(symbol, p, 36, fg)
	elif symbol:
		var span := minf(text_width(caption, BOLD, px), r.size.x - 79.0) + 47
		glyph(symbol, p + Vector2(-span * .5 + 17, 0), 33, fg)
		txt(caption, p.x + 24, p.y, px, fg, BOLD, 1, r.size.x - 79.0)
	else:
		txt(caption, p.x, p.y, px, fg, BOLD, 1, r.size.x - 20.0)


func glyph(id: String, p: Vector2, side: float, c: Color) -> void:
	# Icons on a 32-unit square, independent of font coverage.
	var s := side / 32.0
	draw_set_transform(p, 0, Vector2.ONE * s)
	var o := Vector2.ZERO
	match id:
		"play":
			poly([Vector2(-9, -14), Vector2(14, 0), Vector2(-9, 14)], c)
		"pause":
			for x in [-9, 3]:
				draw_rect(Rect2(x, -12, 6.5, 24), c)
		"plus", "minus", "close":
			if id == "close":
				draw_set_transform(p, PI / 4, Vector2.ONE * s)
			draw_line(Vector2(-11, 0), Vector2(11, 0), c, 4, true)
			if id != "minus":
				draw_line(Vector2(0, -11), Vector2(0, 11), c, 4, true)
		"arrow", "back":
			if id == "back":
				draw_set_transform(p, PI, Vector2.ONE * s)
			stroke([Vector2(2, -10), Vector2(12, 0), Vector2(2, 10)], c, 3.7)
			draw_line(Vector2(-13, 0), Vector2(10, 0), c, 3.7, true)
		"next":
			stroke([Vector2(-5, -10), Vector2(5, 0), Vector2(-5, 10)], c, 3.4)
		"fit":
			for i in 4:
				draw_set_transform(p, i * PI / 2, Vector2.ONE * s)
				stroke([Vector2(-12, -4), Vector2(-12, -12), Vector2(-4, -12)], c, 3)
		"retry", "undo":
			ring(o, 11, c, 3.1, -PI * .9, PI * .77)
			poly([Vector2(-14, -12), Vector2(-14, 0), Vector2(-3, -4)], c)
		"resend":
			for i in [-1, 1]:
				ring(o, 13, c, 2.7, (i + 1) * PI / 2 - .98, (i + 1) * PI / 2 + 1.0)
				ring(o, 8, c, 2.5, (i + 1) * PI / 2 - .92, (i + 1) * PI / 2 + .92)
			draw_circle(o, 3.1, c)
		"guard":
			stroke(
				[
					Vector2(0, -14),
					Vector2(11, -10),
					Vector2(11, 0),
					Vector2(8, 7),
					Vector2(0, 14),
					Vector2(-8, 7),
					Vector2(-11, 0),
					Vector2(-11, -10),
					Vector2(0, -14)
				],
				c,
				3
			)
			stroke([Vector2(-5, -1), Vector2(-1, 3), Vector2(6, -4)], c, 2.6)
		"filter":
			for i in 3:
				draw_line(Vector2(-13 + 4 * i, -9 + 9 * i), Vector2(13 - 4 * i, -9 + 9 * i), c, 3.5)
		"check":
			stroke([Vector2(-12, 0), Vector2(-4, 8), Vector2(12, -9)], c, 4)
		"mail":
			draw_rect(Rect2(-13, -9, 26, 18), c, false, 3, true)
			stroke([Vector2(-12, -8), Vector2(0, 2), Vector2(12, -8)], c, 2.7)
		"urgent":
			stroke(
				[Vector2(0, -14), Vector2(13, 0), Vector2(0, 14), Vector2(-13, 0), Vector2(0, -14)], c, 3.2
			)
			poly(
				[
					Vector2(2, -9),
					Vector2(-5, 1),
					Vector2(0, 1),
					Vector2(-2, 9),
					Vector2(6, -2),
					Vector2(1, -2)
				],
				c
			)
		"map":
			stroke(
				[
					Vector2(-13, -8),
					Vector2(-4, -13),
					Vector2(5, -9),
					Vector2(14, -13),
					Vector2(14, 8),
					Vector2(5, 13),
					Vector2(-4, 9),
					Vector2(-13, 13),
					Vector2(-13, -8)
				],
				c,
				2.8
			)
			for x in [-4, 5]:
				draw_line(Vector2(x, -10), Vector2(x, 10), c, 2.3)
		"settings":
			ring(o, 10, c, 4)
			for i in 8:
				var a := Vector2.from_angle(i * PI / 4)
				draw_line(11 * a, 15 * a, c, 4.9, true)
			draw_circle(o, 3.6, c)
		"info":
			ring(o, 13, c, 2.7)
			draw_line(Vector2(0, -1), Vector2(0, 8), c, 3.5)
			draw_circle(Vector2(0, -6), 2.0, c)
		"flag":
			draw_line(Vector2(-9, -14), Vector2(-9, 14), c, 3)
			poly(
				[
					Vector2(-7, -13),
					Vector2(3, -10),
					Vector2(13, -12),
					Vector2(13, 1),
					Vector2(4, 3),
					Vector2(-7, 0)
				],
				c
			)
		"mast":
			stroke([Vector2(-9, 14), Vector2(0, -4), Vector2(9, 14)], c, 2.9)
			draw_line(Vector2(-6, 8), Vector2(6, 8), c, 2.8)
			draw_circle(Vector2(0, -5), 3.6, c)
			for a in [0.0, PI]:
				ring(Vector2(0, -5), 10.4, c, 2.8, a - .83, a + .83)
		"speed":
			for x in [-12, 1]:
				poly([Vector2(x, -10), Vector2(x + 13, 0), Vector2(x, 10)], c)
		"lock":
			ring(Vector2(0, -3), 7, c, 3, PI, TAU)
			draw_rect(Rect2(-10, -3, 20, 15), c)
		"clock":
			ring(o, 12, c, 3)
			stroke([Vector2(0, -8), Vector2(0, 1), Vector2(6, 4)], c, 3)
		"wave":
			for i in 7:
				var h: float = [3, 7, 11, 6, 13, 8, 4][i]
				draw_line(Vector2(4 * i - 12, -h), Vector2(4 * i - 12, h), c, 2.7)
		"star":
			var points := []
			for i in 10:
				points.append(Vector2.from_angle(i * PI / 5 - PI / 2) * (14.5 if i % 2 == 0 else 7.7))
			poly(points, c)
		"bolt":
			poly(
				[
					Vector2(2, -14),
					Vector2(-10, 2),
					Vector2(-1, 2),
					Vector2(-4, 14),
					Vector2(10, -3),
					Vector2(2, -3),
					Vector2(6, -14)
				],
				c
			)
		"shuffle":
			for i in [-1, 1]:
				stroke(
					[Vector2(-14, i * 8), Vector2(-8, i * 8), Vector2(6, -i * 8), Vector2(13, -i * 8)], c, 2.8
				)
				poly([Vector2(9, i * 3), Vector2(9, i * 13), Vector2(16, i * 8)], c)
	draw_set_transform(Vector2.ZERO)
