class_name Pen
extends RefCounted
## Immediate drawing with the same habits as an HTML canvas: save, restore, translate, rotate, scale, alpha.
## Shapes go straight to the RenderingServer. A new canvas item starts only when the clip or shader changes.
## Shapes that come back every frame are kept as meshes, which is what makes a crowded fight cheap on a phone.

const CAP := 6
## Meshes kept before starting over.
const KEEP := 600

var alpha := 1.0
var dash := 0.0
var gap := 0.0
var sharp := 1.0
var font: Font
var body_font: Font

var _root: RID
var _items: Array[RID] = []
var _used := 0
var _ci: RID
var _xf := Transform2D.IDENTITY
var _moved := false
var _stack: Array = []
var _clip := Rect2()
var _clipped := false
var _material := RID()
var _tones := {}
var _circle := PackedVector2Array()
var _arcs := {}
var _blank := PackedVector2Array()
var _glow: Texture2D
var _dot: ImageTexture
var _fans := {}
var _meshes := {}
var _round := RID()
var _kept: Array[RID] = []


func _init(root: RID) -> void:
	_root = root
	for i in 49:
		_circle.append(Vector2.from_angle(TAU * i / 48.0))
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = ramp
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(.5, .5)
	disc.fill_to = Vector2(1, .5)
	disc.width = 128
	disc.height = 128
	_glow = disc
	_round = _build(_fan(48), _circle.slice(0, 48))
	var image := Image.create(64, 64, false, Image.FORMAT_LA8)
	for y in 64:
		for x in 64:
			image.set_pixel(x, y, Color(1, 1, 1, clampf(30.5 - Vector2(x - 31.5, y - 31.5).length(), 0, 1)))
	image.generate_mipmaps()
	_dot = ImageTexture.create_from_image(image)


func free_items() -> void:
	for rid in _items:
		RenderingServer.free_rid(rid)
	_items.clear()
	_forget()
	for rid in _kept:
		RenderingServer.free_rid(rid)
	_kept.clear()
	RenderingServer.free_rid(_round)


func _forget() -> void:
	for key in _meshes:
		RenderingServer.free_rid(_meshes[key])
	_meshes.clear()


func _build(index: PackedInt32Array, points: PackedVector2Array, colors := PackedColorArray()) -> RID:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	if colors.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := RenderingServer.mesh_create()
	RenderingServer.mesh_add_surface_from_arrays(mesh, RenderingServer.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Triangles for a closed shape that bulges outward everywhere.
func _fan(n: int) -> PackedInt32Array:
	if not _fans.has(n):
		var index := PackedInt32Array()
		index.resize((n - 2) * 3)
		for i in n - 2:
			index[i * 3 + 1] = i + 1
			index[i * 3 + 2] = i + 2
		_fans[n] = index
	return _fans[n]


## Triangles between two outlines of the same length, stored one after the other.
func _band(n: int, closed: bool) -> PackedInt32Array:
	var index := PackedInt32Array()
	for i in n if closed else n - 1:
		var j := (i + 1) % n
		index.append_array([i, j, n + j, i, n + j, n + i])
	return index


func _mesh(mesh: RID, at: Transform2D, color: Variant) -> void:
	_sync()
	RenderingServer.canvas_item_add_mesh(_ci, mesh, at, tone(color))


func begin(origin: Vector2) -> void:
	if _meshes.size() > KEEP:
		_forget()
	_used = 0
	_stack.clear()
	_xf = Transform2D(0, origin)
	alpha = 1.0
	_clipped = false
	_material = RID()
	_layer()


func finish() -> void:
	for i in range(_used, _items.size()):
		RenderingServer.canvas_item_clear(_items[i])


func _layer() -> void:
	if _used == _items.size():
		var rid := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(rid, _root)
		RenderingServer.canvas_item_set_draw_index(rid, _used)
		RenderingServer.canvas_item_set_default_texture_filter(rid, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		_items.append(rid)
	_ci = _items[_used]
	_used += 1
	RenderingServer.canvas_item_clear(_ci)
	RenderingServer.canvas_item_set_material(_ci, _material)
	RenderingServer.canvas_item_set_clip(_ci, _clipped)
	RenderingServer.canvas_item_set_custom_rect(_ci, _clipped, _clip)
	_moved = true


func _sync() -> void:
	if _moved:
		RenderingServer.canvas_item_add_set_transform(_ci, _xf)
		_moved = false


func tone(value: Variant) -> Color:
	var shade: Color
	if value is Color:
		shade = value
	elif _tones.has(value):
		shade = _tones[value]
	else:
		shade = Color.html(value)
		_tones[value] = shade
	shade.a *= alpha
	return shade


func save() -> void:
	_stack.append([_xf, alpha, _clipped, _clip])


func restore() -> void:
	var old: Array = _stack.pop_back()
	_xf = old[0]
	alpha = old[1]
	_moved = true
	if _clipped != old[2] or (_clipped and _clip != old[3]):
		_clipped = old[2]
		_clip = old[3]
		_layer()


func translate(x: float, y: float) -> void:
	_xf = _xf.translated_local(Vector2(x, y))
	_moved = true


func rotate(a: float) -> void:
	_xf = _xf.rotated_local(a)
	_moved = true


func scale(x: float, y: float) -> void:
	_xf = _xf.scaled_local(Vector2(x, y))
	_moved = true


## Only for unrotated space. The previous clip comes back with restore().
func clip(x: float, y: float, w: float, h: float) -> void:
	var area := _xf * Rect2(x, y, w, h)
	_clip = _clip.intersection(area) if _clipped else area
	_clipped = true
	_layer()


func shader(material: RID) -> void:
	_material = material
	_layer()


func rect(x: float, y: float, w: float, h: float, color: Variant) -> void:
	_sync()
	RenderingServer.canvas_item_add_rect(_ci, Rect2(x, y, w, h), tone(color))


func fade_rect(x: float, y: float, w: float, h: float, top: Variant, bottom: Variant) -> void:
	_sync()
	var a := tone(top)
	var b := tone(bottom)
	RenderingServer.canvas_item_add_triangle_array(_ci, PackedInt32Array([0, 1, 2, 0, 2, 3]),
		PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), PackedColorArray([a, a, b, b]))


## Like fade_rect, but from the left edge to the right.
func side_fade(x: float, y: float, w: float, h: float, left: Variant, right: Variant) -> void:
	_sync()
	var a := tone(left)
	var b := tone(right)
	RenderingServer.canvas_item_add_triangle_array(_ci, PackedInt32Array([0, 1, 2, 0, 2, 3]),
		PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), PackedColorArray([a, b, b, a]))


func _corner(steps: int) -> PackedVector2Array:
	if not _arcs.has(steps):
		var arc := PackedVector2Array()
		for side in 4:
			for i in steps + 1:
				arc.append(Vector2.from_angle(PI + (side + float(i) / steps) * PI / 2))
		_arcs[steps] = arc
	return _arcs[steps]


func round_shape(x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	r = minf(r, minf(w, h) / 2)
	if r < .75:
		return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	var steps := 3 if r < 4 else 5 if r < 11 else 7
	var arc := _corner(steps)
	var out := PackedVector2Array()
	out.resize(arc.size())
	var n := steps + 1
	for i in arc.size():
		var side := i / n
		out[i] = Vector2(x + r if side == 0 or side == 3 else x + w - r, y + r if side < 2 else y + h - r) + arc[i] * r
	return out


## The same corner count as another outline, whatever the radius.
func _round_like(count: int, x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	r = minf(r, minf(w, h) / 2)
	var out := PackedVector2Array()
	var n := count / 4
	for q in _corner(n - 1):
		var side := out.size() / n
		out.append(Vector2(x + r if side == 0 or side == 3 else x + w - r, y + r if side < 2 else y + h - r) + q * r)
	return out


func box(x: float, y: float, w: float, h: float, r: float, fill: Variant = null, edge: Variant = null, thick := 1.0) -> void:
	if w <= 0 or h <= 0:
		return
	if r < .75 and edge == null:
		rect(x, y, w, h, fill)
		return
	# Bars that slide reuse a handful of widths.
	w = snappedf(w, .25)
	h = snappedf(h, .25)
	if w <= 0 or h <= 0:
		return
	var at := Transform2D(0, Vector2(x, y))
	if fill != null:
		var key := Vector3(w, h, r)
		if not _meshes.has(key):
			var points := round_shape(0, 0, w, h, r)
			_meshes[key] = _build(_fan(points.size()), points)
		_mesh(_meshes[key], at, fill)
	if edge != null:
		var key := Vector4(w, h, r, thick)
		if not _meshes.has(key):
			var t := thick / 2
			# Both outlines need the same corners, so a nearly square corner keeps a hint of a curve.
			var points := round_shape(-t, -t, w + thick, h + thick, maxf(r, .75) + t)
			var inner := _round_like(points.size(), t, t, w - thick, h - thick, maxf(0, r - t))
			points.append_array(inner)
			_meshes[key] = _build(_band(inner.size(), true), points)
		_mesh(_meshes[key], at, edge)


func convex(points: PackedVector2Array, color: Variant) -> void:
	_sync()
	if points.size() == 4:
		RenderingServer.canvas_item_add_primitive(_ci, points, PackedColorArray([tone(color)]), PackedVector2Array(), RID())
		return
	RenderingServer.canvas_item_add_triangle_array(_ci, _fan(points.size()), points, PackedColorArray([tone(color)]))


func points_of(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(flat.size() / 2)
	for i in out.size():
		out[i] = Vector2(flat[i * 2], flat[i * 2 + 1])
	return out


## Filled shape from a flat list: x, y, x, y.
func poly(flat: Array, color: Variant) -> void:
	shape(points_of(flat), color)


func shape(points: PackedVector2Array, color: Variant) -> void:
	var index := Geometry2D.triangulate_polygon(points)
	if index.is_empty():
		return
	_sync()
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, PackedColorArray([tone(color)]))


func shaded(points: PackedVector2Array, colors: PackedColorArray) -> void:
	var index := Geometry2D.triangulate_polygon(points)
	if index.is_empty():
		return
	_sync()
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, colors)


## A band of triangles from points that alternate between its two edges, with a colour at every point.
## Cheaper than shaded() because nothing has to be triangulated.
func strip(points: PackedVector2Array, colors: PackedColorArray) -> void:
	_sync()
	var index := PackedInt32Array()
	for i in range(0, points.size() - 2, 2):
		index.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, colors)


func stroke(points: PackedVector2Array, color: Variant, w: float, closed := false) -> void:
	_sync()
	if closed:
		# Start in the middle of a side so the seam is never on a corner.
		var loop := PackedVector2Array([(points[points.size() - 1] + points[0]) / 2])
		loop.append_array(points)
		loop.append(loop[0])
		points = loop
	RenderingServer.canvas_item_add_polyline(_ci, points, PackedColorArray([tone(color)]), w)


## Round ends, like the rest of the game's lines.
func line(x: float, y: float, a: float, b: float, color: Variant, w := 1.0) -> void:
	var from := Vector2(x, y)
	var to := Vector2(a, b)
	var way := (to - from).normalized()
	if dash > 0:
		_sync()
		var marks := PackedVector2Array()
		var at := 0.0
		var total := from.distance_to(to)
		while at < total:
			marks.append(from + way * (at - w / 2))
			marks.append(from + way * (minf(total, at + dash) + w / 2))
			at += dash + gap
		if marks.size():
			RenderingServer.canvas_item_add_multiline(_ci, marks, PackedColorArray([tone(color)]), w)
		return
	if way == Vector2.ZERO:
		return
	if w <= 3:
		_sync()
		RenderingServer.canvas_item_add_line(_ci, from - way * w / 2, to + way * w / 2, tone(color), w)
		return
	convex(capsule(from, to, w / 2), color)


func capsule(from: Vector2, to: Vector2, r: float) -> PackedVector2Array:
	var base := (to - from).angle()
	var out := PackedVector2Array()
	for i in CAP + 1:
		out.append(to + Vector2.from_angle(base - PI / 2 + PI * i / CAP) * r)
	for i in CAP + 1:
		out.append(from + Vector2.from_angle(base + PI / 2 + PI * i / CAP) * r)
	return out


func disc(x: float, y: float, r: float, color: Variant) -> void:
	if r <= 9:
		# Small dots share one picture, so any number of them is a single draw.
		_sync()
		var d := r * 32 / 30
		RenderingServer.canvas_item_add_texture_rect(_ci, Rect2(x - d, y - d, d * 2, d * 2), _dot.get_rid(), false, tone(color))
		return
	_mesh(_round, Transform2D(Vector2(r, 0), Vector2(0, r), Vector2(x, y)), color)


func oval(x: float, y: float, a: float, b: float, color: Variant) -> void:
	_mesh(_round, Transform2D(Vector2(a, 0), Vector2(0, b), Vector2(x, y)), color)


## w 0 fills the disc. k is how much of the circle is drawn, clockwise from the top.
func ring(x: float, y: float, r: float, color: Variant, w := 0.0, k := 1.0) -> void:
	if r <= 0:
		return
	if w <= 0:
		disc(x, y, r, color)
	elif k < 1:
		arc(x, y, r, -PI / 2, -PI / 2 + TAU * k, color, w)
	elif dash > 0:
		_sync()
		var marks := PackedVector2Array()
		var n := int(TAU * r / (dash + gap))
		for i in n:
			var a := TAU * i / n
			marks.append(Vector2(x, y) + Vector2.from_angle(a - w / 2 / r) * r)
			marks.append(Vector2(x, y) + Vector2.from_angle(a + (dash + w / 2) / r) * r)
		RenderingServer.canvas_item_add_multiline(_ci, marks, PackedColorArray([tone(color)]), w)
	else:
		# Thickness as a share of the radius, so a growing ring reuses a few meshes.
		var share := clampi(roundi(w / r * 200), 1, 400)
		if not _meshes.has(share):
			var half := share / 400.0
			var points := PackedVector2Array()
			for k2 in [1 + half, maxf(0, 1 - half)]:
				for i in 48:
					points.append(_circle[i] * k2)
			_meshes[share] = _build(_band(48, true), points)
		_mesh(_meshes[share], Transform2D(Vector2(r, 0), Vector2(0, r), Vector2(x, y)), color)


func arc(x: float, y: float, r: float, from: float, to: float, color: Variant, w: float) -> void:
	var turn := snappedf(to - from, .02)
	if absf(turn) < .01:
		return
	r = snappedf(r, .25)
	w = snappedf(w, .25)
	var key := Vector3(turn, r, -w)
	if not _meshes.has(key):
		# One outline for the whole bar, so see-through arcs never double at the ends.
		var n := maxi(2, ceili(absf(turn) * 8))
		var out := PackedVector2Array()
		for i in n + 1:
			out.append(Vector2.from_angle(turn * i / n) * (r + w / 2))
		for i in range(1, CAP):
			out.append(Vector2.from_angle(turn) * r + Vector2.from_angle(turn + PI * i / CAP) * w / 2)
		for i in range(n, -1, -1):
			out.append(Vector2.from_angle(turn * i / n) * (r - w / 2))
		for i in range(1, CAP):
			out.append(Vector2(r, 0) + Vector2.from_angle(PI + PI * i / CAP) * w / 2)
		_meshes[key] = _build(Geometry2D.triangulate_polygon(out), out)
	_mesh(_meshes[key], Transform2D(from, Vector2(x, y)), color)


func sector(x: float, y: float, r: float, from: float, to: float, color: Variant) -> void:
	if r <= 0:
		return
	var points := PackedVector2Array([Vector2(x, y)])
	var n := maxi(6, ceili(absf(to - from) * 6))
	for i in n + 1:
		points.append(Vector2(x, y) + Vector2.from_angle(lerpf(from, to, float(i) / n)) * r)
	convex(points, color)


## Everything outside a circle.
func outside(x: float, y: float, r: float, color: Variant) -> void:
	_sync()
	var points := PackedVector2Array()
	var index := PackedInt32Array()
	for i in 49:
		points.append(Vector2(x, y) + _circle[i] * r)
		points.append(Vector2(x, y) + _circle[i] * 1400)
		if i < 48:
			var at := i * 2
			index.append_array([at, at + 1, at + 3, at, at + 3, at + 2])
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, PackedColorArray([tone(color)]))


func glow(x: float, y: float, r: float, color: Variant) -> void:
	_sync()
	RenderingServer.canvas_item_add_texture_rect(_ci, Rect2(x - r, y - r, r * 2, r * 2), _glow.get_rid(), false, tone(color))


func picture(texture: Texture2D, x: float, y: float, w: float, h: float, tint: Variant = Color.WHITE) -> void:
	_sync()
	RenderingServer.canvas_item_add_texture_rect(_ci, Rect2(x, y, w, h), texture.get_rid(), false, tone(tint))


func part(texture: Texture2D, from: Rect2, x: float, y: float, w: float, h: float, tint: Variant = Color.WHITE) -> void:
	_sync()
	RenderingServer.canvas_item_add_texture_rect_region(_ci, Rect2(x, y, w, h), texture.get_rid(), from, tone(tint))


func textured(points: PackedVector2Array, uvs: PackedVector2Array, texture: Texture2D, tint: Color) -> void:
	_sync()
	var index := PackedInt32Array()
	for i in range(1, points.size() - 1):
		index.append_array([0, i, i + 1])
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, PackedColorArray([tint]), uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())


## Quads, four corners each, with a colour at every corner. A shader may read those colours as data.
func quads(points: PackedVector2Array, uvs: PackedVector2Array, colors: PackedColorArray, texture: Texture2D) -> void:
	_sync()
	var index := PackedInt32Array()
	for i in range(0, points.size(), 4):
		index.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	RenderingServer.canvas_item_add_triangle_array(_ci, index, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())


func measure(t: String, n: float) -> float:
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * n / 64


func text(t: String, x: float, y: float, n: float, color: Variant = "#fff9ea", align := "center") -> void:
	if t.is_empty() or n <= 0:
		return
	var size := roundi(n)
	var k := n / size
	var wide := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * k
	var left := x - wide / 2 if align == "center" else x - wide if align == "right" else x
	# Keep the glyph cache small: raster detail moves in half steps.
	var detail := clampf(ceilf(_xf.get_scale().x * sharp * k * 2) / 2, .5, 8)
	save()
	translate(left, y + n * MIDDLE)
	if absf(k - 1) > .001:
		scale(k, k)
	_sync()
	font.draw_string(_ci, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone(color), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, detail)
	restore()


## From the line the text is centred on down to the baseline, per font pixel.
const MIDDLE := .306


## A drawing made of flat polygons, packed into one mesh.
class Stamp:
	var index := PackedInt32Array()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var mesh := RID()

	func add(shape: PackedVector2Array, color: Color) -> void:
		var cut := Geometry2D.triangulate_polygon(shape)
		var base := points.size()
		for i in cut:
			index.append(base + i)
		points.append_array(shape)
		for i in shape.size():
			colors.append(color)

	func add_rect(x: float, y: float, w: float, h: float, color: Color) -> void:
		var base := points.size()
		index.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		points.append_array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
		colors.append_array([color, color, color, color])


## For shapes that change every frame and are not worth keeping.
func mesh_once(art: Stamp) -> void:
	_sync()
	RenderingServer.canvas_item_add_triangle_array(_ci, art.index, art.points, art.colors)


func stamp(art: Stamp, at := Transform2D.IDENTITY) -> void:
	if not art.mesh.is_valid():
		art.mesh = _build(art.index, art.points, art.colors)
		_kept.append(art.mesh)
	_mesh(art.mesh, at, Color.WHITE)
