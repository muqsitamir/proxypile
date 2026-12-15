@tool
class_name KitchenPoster
extends Node3D
## A framed poster on the kitchen wall. The art is drawn in code (2D shapes and the built-in
## font) into a texture once at start-up, so there are no image files to manage. Move or
## resize posters in the editor: each is a node in scenes/kitchen.tscn.
##
## Rule: no pictures of the 10 pantry ingredients, so a poster never competes with the shelf
## while the participant is searching. Origin: centre of the poster, front facing +Z.

const PX := Vector2i(512, 704)
const ASPECT := 704.0 / 512.0

@export_enum("whisk", "stir", "donut", "cookie", "bon", "chef", "mini") var design := "whisk":
	set(v):
		design = v
		_rebuild()
@export var width := 0.55:
	set(v):
		width = v
		_rebuild()
@export var frame_color := Color(0.44, 0.3, 0.19):
	set(v):
		frame_color = v
		_rebuild()

var _built: Array[Node] = []
var _material: StandardMaterial3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for n in _built:
		if is_instance_valid(n):
			n.queue_free()
	_built.clear()
	var h := width * ASPECT
	# Frame (a slim box behind the print) and the print itself.
	var mb := MeshBatch.new()
	var f := 0.025
	mb.box_at(Vector3(0, 0, -0.012), Vector3(width + 2 * f, h + 2 * f, 0.02), frame_color, 0.85, false)
	mb.box_at(Vector3(0, 0, -0.004), Vector3(width + 0.01, h + 0.01, 0.006), Color(0.97, 0.95, 0.9), 1.0, false)
	_add(mb.commit(self, MeshBatch.material(), "Frame"))
	var quad := QuadMesh.new()
	quad.size = Vector2(width, h)
	var mi := MeshInstance3D.new()
	mi.name = "Print"
	mi.mesh = quad
	mi.position = Vector3(0, 0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = StandardMaterial3D.new()
	_material.roughness = 0.9
	_material.metallic_specular = 0.1
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = _material
	_add(mi)
	_render_art()


func _add(n: Node) -> void:
	if n == null:
		return
	if n.get_parent() == null:
		add_child(n)
	_built.append(n)


## Draws the art in a one-shot 2D viewport, then keeps it as a mipmapped texture.
func _render_art() -> void:
	var vp := SubViewport.new()
	vp.size = PX
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var art := PosterArt.new()
	art.design = design
	vp.add_child(art)
	add_child(vp)
	_material.albedo_texture = vp.get_texture()
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_material.albedo_texture = ImageTexture.create_from_image(img)
	vp.queue_free()


## The poster art. 512 x 704 canvas.
class PosterArt:
	extends Node2D

	const W := 512.0
	const H := 704.0
	const INK := Color(0.16, 0.13, 0.12)
	const CREAM := Color(0.99, 0.95, 0.86)

	var design := "whisk"
	var _font: Font

	func _ready() -> void:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 1.1
		fv.spacing_glyph = 2
		_font = fv

	func _draw() -> void:
		match design:
			"whisk": _whisk()
			"stir": _stir()
			"donut": _donut()
			"cookie": _cookie()
			"bon": _bon()
			"chef": _chef()
			"mini": _mini()

	# --- Helpers ---

	func _bg(c: Color) -> void:
		draw_rect(Rect2(0, 0, W, H), c)

	func _border(c: Color, inset := 18.0, w := 5.0) -> void:
		draw_rect(Rect2(inset, inset, W - 2 * inset, H - 2 * inset), c, false, w)

	func _rays(center: Vector2, n: int, c: Color, r := 900.0) -> void:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 0.5) / n
			draw_colored_polygon(PackedVector2Array([center, center + Vector2.from_angle(a0) * r,
				center + Vector2.from_angle(a1) * r]), c)

	func _text(s: String, y: float, size: int, c: Color, outline := Color(0, 0, 0, 0), ow := 0) -> void:
		if ow > 0:
			draw_string_outline(_font, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, ow, outline)
		draw_string(_font, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, c)

	func _ellipse(center: Vector2, r: Vector2, c: Color, filled := true, w := 4.0, rot := 0.0) -> void:
		draw_set_transform(center, rot, r / maxf(r.x, r.y))
		if filled:
			draw_circle(Vector2.ZERO, maxf(r.x, r.y), c)
		else:
			draw_arc(Vector2.ZERO, maxf(r.x, r.y), 0, TAU, 64, c, w * maxf(r.x, r.y) / minf(r.x, r.y) * 0.6, true)
		draw_set_transform(Vector2.ZERO)

	func _star(center: Vector2, r: float, c: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + TAU * i / 10.0
			pts.append(center + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
		draw_colored_polygon(pts, c)

	func _bar(a: Vector2, b: Vector2, w: float, c: Color) -> void:
		draw_line(a, b, c, w, true)
		draw_circle(a, w / 2, c)
		draw_circle(b, w / 2, c)

	# --- Designs ---

	func _whisk() -> void:
		var bg := Color(0.13, 0.5, 0.52)
		_bg(bg)
		_rays(Vector2(W / 2, 380), 24, bg.lightened(0.12))
		draw_circle(Vector2(W / 2, 380), 150, bg.lightened(0.22))
		# Whisk: wire loops above a wooden handle.
		var top := Vector2(W / 2, 250)
		var steel := Color(0.9, 0.92, 0.95)
		for k in 4:
			var rx := 30.0 + k * 22.0
			_ellipse(top + Vector2(0, 90), Vector2(rx, 120), steel, false, 3.0)
		draw_rect(Rect2(W / 2 - 22, 300, 44, 40), steel.darkened(0.2))
		_bar(Vector2(W / 2, 345), Vector2(W / 2, 520), 40, Color(0.66, 0.42, 0.24))
		draw_circle(Vector2(W / 2, 535), 12, CREAM)
		_text("WHISK", 120, 96, CREAM, INK, 14)
		_text("TAKER", 650, 96, CREAM, INK, 14)
		_border(CREAM)

	func _stir() -> void:
		var bg := Color(0.95, 0.55, 0.2)
		_bg(bg)
		_rays(Vector2(W / 2, 420), 20, bg.lightened(0.1))
		# Steam swirls.
		for k in 3:
			var pts := PackedVector2Array()
			for i in 30:
				var t := i / 29.0
				pts.append(Vector2(W / 2 - 80 + k * 80 + sin(t * TAU * 1.2 + k) * 18, 330 - t * 130))
			draw_polyline(pts, CREAM, 8, true)
		# Pot.
		var navy := Color(0.14, 0.2, 0.36)
		draw_rect(Rect2(W / 2 - 140, 350, 280, 170), navy)
		_ellipse(Vector2(W / 2, 520), Vector2(140, 26), navy)
		draw_rect(Rect2(W / 2 - 160, 338, 320, 26), navy.lightened(0.15))
		_bar(Vector2(W / 2 - 175, 380), Vector2(W / 2 - 210, 380), 22, navy.lightened(0.15))
		_bar(Vector2(W / 2 + 175, 380), Vector2(W / 2 + 210, 380), 22, navy.lightened(0.15))
		# Wooden spoon stuck in at an angle.
		_bar(Vector2(W / 2 + 40, 345), Vector2(W / 2 + 150, 200), 16, Color(0.85, 0.62, 0.38))
		_ellipse(Vector2(W / 2 + 160, 185), Vector2(26, 38), Color(0.85, 0.62, 0.38), true, 4.0, 0.65)
		_text("STIR", 140, 110, CREAM, INK, 14)
		_text("CRAZY", 640, 104, CREAM, INK, 14)
		_border(CREAM)

	func _donut() -> void:
		var bg := Color(0.98, 0.7, 0.78)
		_bg(bg)
		for i in 9:
			for j in 12:
				if (i + j) % 2 == 0:
					draw_circle(Vector2(30 + i * 60, 30 + j * 60), 6, bg.lightened(0.25))
		var c := Vector2(W / 2, 370)
		draw_circle(c, 165, Color(0.86, 0.6, 0.35))
		# Wavy icing.
		var pts := PackedVector2Array()
		for i in 72:
			var a := TAU * i / 72.0
			pts.append(c + Vector2.from_angle(a) * (140 + sin(a * 9) * 9))
		draw_colored_polygon(pts, Color(0.55, 0.25, 0.45))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var sprinkle := [Color(1, 1, 1), Color(0.3, 0.75, 0.9), Color(1.0, 0.85, 0.3), Color(0.5, 0.85, 0.5)]
		for i in 46:
			var a := rng.randf() * TAU
			var r := rng.randf_range(70, 125)
			var p := c + Vector2.from_angle(a) * r
			var d := Vector2.from_angle(rng.randf() * TAU) * 9
			_bar(p - d, p + d, 7, sprinkle[i % sprinkle.size()])
		draw_circle(c, 58, bg)
		_text("DONUT", 130, 100, CREAM, INK, 14)
		_text("GIVE UP!", 650, 84, CREAM, INK, 14)
		_border(CREAM)

	func _cookie() -> void:
		var bg := Color(0.3, 0.55, 0.72)
		_bg(bg)
		_rays(Vector2(W / 2, 380), 28, bg.lightened(0.08))
		var c := Vector2(W / 2, 380)
		draw_circle(c, 160, Color(0.84, 0.62, 0.36))
		draw_circle(c, 150, Color(0.9, 0.7, 0.42))
		# A bite out of the top right.
		for k in 3:
			draw_circle(c + Vector2.from_angle(-0.7 + k * 0.28) * 165, 36, bg.lightened(0.04) if k == 1 else bg)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 14:
			var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 120)
			_ellipse(p, Vector2(15, 12), Color(0.32, 0.2, 0.14), true, 4.0, rng.randf() * PI)
		_text("ONE TOUGH", 125, 80, CREAM, INK, 14)
		_text("COOKIE", 650, 100, CREAM, INK, 14)
		_border(CREAM)

	func _bon() -> void:
		var navy := Color(0.15, 0.22, 0.4)
		_bg(CREAM)
		_border(navy, 16, 8)
		_border(navy, 30, 3)
		# Crossed fork and knife.
		var c := Vector2(W / 2, 450)
		draw_set_transform(c, 0.6, Vector2(0.8, 0.8))
		draw_rect(Rect2(-10, -40, 20, 200), navy)
		draw_rect(Rect2(-26, -150, 52, 26), navy)
		for k in 4:
			draw_rect(Rect2(-26 + k * 15, -210, 8, 70), navy)
		draw_set_transform(c, -0.6, Vector2(0.8, 0.8))
		draw_rect(Rect2(-10, -40, 20, 200), navy)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -40), Vector2(14, -40), Vector2(14, -215),
			Vector2(-12, -160)]), navy)
		draw_set_transform(Vector2.ZERO)
		for k in 5:
			_star(Vector2(W / 2 - 120 + k * 60, 608), 13, Color(0.9, 0.45, 0.3))
		_text("BON", 140, 100, navy)
		_text("APPETIT", 230, 76, navy)
		_text("THE MINI KITCHEN", 660, 30, navy)

	func _chef() -> void:
		var bg := Color(0.16, 0.18, 0.3)
		_bg(bg)
		var gold := Color(0.98, 0.78, 0.35)
		for k in 12:
			_star(Vector2(W / 2, 370) + Vector2.from_angle(TAU * k / 12.0) * 200, 14, gold)
		# Chef's hat.
		var white := Color(0.98, 0.98, 0.96)
		for p in [Vector2(-70, -30), Vector2(0, -60), Vector2(70, -30)]:
			draw_circle(Vector2(W / 2, 340) + p, 72, white)
		draw_rect(Rect2(W / 2 - 100, 330, 200, 110), white)
		draw_rect(Rect2(W / 2 - 105, 430, 210, 40), Color(0.85, 0.85, 0.82))
		_text("HATS OFF", 130, 86, gold)
		_text("TO THE CHEF", 640, 64, gold)

	func _mini() -> void:
		var bg := Color(0.5, 0.64, 0.5)
		_bg(bg)
		_rays(Vector2(W / 2, 380), 18, bg.lightened(0.08))
		var pot := Color(0.95, 0.4, 0.3)
		# A big pot and its tiny copy.
		draw_rect(Rect2(90, 300, 220, 170), pot)
		draw_rect(Rect2(75, 288, 250, 22), pot.darkened(0.15))
		_ellipse(Vector2(200, 470), Vector2(110, 20), pot)
		draw_rect(Rect2(360, 420, 66, 50), pot)
		draw_rect(Rect2(355, 414, 76, 9), pot.darkened(0.15))
		_ellipse(Vector2(393, 470), Vector2(33, 7), pot)
		# Dotted arc from the big pot to the small one.
		for i in 9:
			var t := i / 8.0
			draw_circle(Vector2(lerpf(260, 393, t), 270 - sin(t * PI) * 90 + t * 120), 6, CREAM)
		_text("THINK SMALL", 130, 66, CREAM, INK, 12)
		_text("COOK BIG", 650, 86, CREAM, INK, 14)
		_border(CREAM)
