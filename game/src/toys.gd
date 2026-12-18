extends "res://src/field.gd"
## The toys and the block rail round the arena.
## Sheets come from tools/pack_toys.cjs. Every toy stands on the same spot of its cell and looks right.

const TOYS := ["duck", "bear", "plane", "robot", "dino", "elephant", "soldier", "truck"]
## Cells of the fight sheet, 8 across: 12 idle, 6 winding up, 5 flying, 9 bouncing back, 16 falling over.
const IDLE := 0
const WIND := 12
const FLY := 18
const BACK := 23
const FALL := 32
## The big sheet for menus, 7 across: 12 idle, 16 of the toy's own trick.
const TRICK := 12
## A toy cell is this much wider than the size asked for, and its feet sit this far below the middle.
const TOY_SCALE := 1.3
const TOY_FOOT := .21
const FOOT_LINE := .32

## Enemies that are toys already. The others still use their stand-in picture.
const MOBS := {"sword": "teeth", "archer": "card", "heavy": "monkey", "boss_mage": "toybox", "lancer": "train", "guard": "crab", "bomber": "frog",
	"alchemist": "croc", "crossbow": "jack", "priest": "musicbox", "powder": "balloon", "twin": "yoyo", "spike": "top", "boss_guard": "king", "king_card": "card_king"}
## Tall bosses are shot in a wider cell with their feet lower. [cell size against the others, foot below the middle]
const TALL := {"card_king": [1.3, .3]}
## Cells of an enemy sheet, 8 across: 12 idle, 8 warning, 12 attacking, 12 falling over, 8 walking.
const WARN := 12
const STRIKE := 20
const DROP := 32
const WALK := 44
## The walk loop shows this long after the enemy last stepped, so a short stop does not flicker.
const WALK_HOLD := .2
## A cell is 5 units wide. This many pixels for each pixel of the enemy's radius, feet a quarter below the middle.
const MOB_SCALE := 5.2
const MOB_FOOT := .25
## The king's shield is drawn from 32 sides. Cell 0 faces right, then clockwise.
const SHIELD_TURNS := 32

## Block colours of each arena: two alternating blocks and the corner post.
const RAILS := [
	["#ffe6ae", "#edbe86", "#e9825b"], ["#f3dca6", "#d98a5e", "#5fa39a"], ["#fff7e8", "#f3b8c4", "#8e7cc3"],
	["#fff7e8", "#5e93be", "#f87371"], ["#ffe6ae", "#e39a56", "#5e9a78"], ["#e2def7", "#7f8fe0", "#ffbc29"]]
## The camera looks down at 35 degrees: depth shrinks by the sine, height by the cosine. 30 pixels to a unit.
const DEPTH := .5736
const RISE := .8192
const RAIL_WIDE := 10.8
const RAIL_TALL := 15.0

## The cartoon light, see shaders/toon.gdshader. Toys get a line, the arena does not, so toys stand out.
const TOON_FILE := "res://art/toon.json"

var looks := {}
var toons := {}
var flat_look: ShaderMaterial
var toy_sheets := {}
var toy_faces := {}
var mob_sheets := {}
var rails := {}
var was_dashing := false
var fly_from := -9.0
var back_from := -9.0


func read_toon() -> void:
	looks = (ResourceLoader.load(TOON_FILE, "", ResourceLoader.CACHE_MODE_REPLACE) as JSON).data.duplicate(true)
	apply_toon()


func write_toon() -> bool:
	var file := FileAccess.open(TOON_FILE, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(looks, "\t", false) + "\n")


func apply_toon() -> void:
	for file: String in toons:
		_tune(file)
	rails.clear()


func _tune(file: String) -> void:
	var look: ShaderMaterial = toons[file]
	# The toy icons get the same cartoon light and line as the toys.
	var kind: String = "toy" if file.get_file().get_slice("_", 0) in TOYS + MOBS.values() or file.begins_with("ui/") else "map"
	for key: String in looks[kind]:
		var value: Variant = looks[kind][key]
		look.set_shader_parameter(key, Color.html(value) if value is String else value)
	# The big menu cells are shown larger, so their line is thinner in the sheet and the border gets smoothed.
	if file.ends_with("_menu"):
		look.set_shader_parameter("line", looks.toy.line * .6)
		look.set_shader_parameter("soft", maxf(looks.toy.soft, .035))
		look.set_shader_parameter("ease", 1.0)


## What the shadow side of the block wall is multiplied by, the same as in the arena picture.
func wall_shade() -> Color:
	return Color.WHITE.lerp(Color.html(looks.map.shade), looks.map.deep)


## Turns the cartoon light on for one picture. Its light lies beside it, as name_light.webp.
func toon(file: String) -> void:
	if not toons.has(file):
		var out := ShaderMaterial.new()
		out.shader = load("res://shaders/toon.gdshader")
		out.set_shader_parameter("guide", load("res://art/%s_light.webp" % file))
		toons[file] = out
		_tune(file)
	pen.shader(toons[file].get_rid())


func toy_sheet(id: String, big: bool) -> Texture2D:
	var key := id + ("_menu" if big else "")
	if not toy_sheets.has(key):
		# A sheet is large, so only the toy on screen stays in memory.
		for old: String in toy_sheets.keys():
			if old.trim_suffix("_menu") != id:
				toy_sheets.erase(old)
				toons.erase("toys/" + old)
		toy_sheets[key] = load("res://art/toys/%s.webp" % key)
	return toy_sheets[key]


func toy_face(id: String) -> Texture2D:
	if not toy_faces.has(id):
		toy_faces[id] = load("res://art/toys/%s_face.webp" % id)
	return toy_faces[id]


func toy(id: String, cell: int, x: float, y: float, size: float, flip := false, big := false, flat: Variant = null) -> void:
	var across := 7 if big else 8
	var edge := 576.0 if big else 384.0
	var w := size * TOY_SCALE
	pen.save()
	pen.translate(x, y + size * FOOT_LINE - w * TOY_FOOT)
	if flip:
		pen.scale(-1, 1)
	if flat == null:
		toon("toys/" + id + ("_menu" if big else ""))
	else:
		pen.shader(flat_look.get_rid())
	@warning_ignore("integer_division")
	pen.part(toy_sheet(id, big), Rect2(cell % across * edge, cell / across * edge, edge, edge), -w / 2, -w / 2, w, w, Color.WHITE if flat == null else flat)
	pen.shader(RID())
	pen.restore()


func mob_sheet(id: String) -> Texture2D:
	if not mob_sheets.has(id):
		mob_sheets[id] = load("res://art/foes/%s.webp" % id)
	return mob_sheets[id]


## The bosses are large and rare, so they leave the memory after their fight.
func drop_king() -> void:
	for id in ["king", "king_shield", "toybox", "card_king"]:
		mob_sheets.erase(id)
		toons.erase("foes/" + id)


## x and y are where it stands, size is its radius.
func mob(id: String, cell: int, x: float, y: float, size: float, flip := false, white := 0.0, glow := Color(1, .97, .9)) -> void:
	var sheet := mob_sheet(id)
	var edge := sheet.get_width() / 8.0
	var tall: Array = TALL.get(id, [1.0, MOB_FOOT])
	var w: float = size * MOB_SCALE * tall[0]
	var foot: float = tall[1]
	pen.save()
	pen.translate(x, y)
	if flip:
		pen.scale(-1, 1)
	@warning_ignore("integer_division")
	var part := Rect2(cell % 8 * edge, cell / 8 * edge, edge, edge)
	toon("foes/" + id)
	pen.part(sheet, part, -w / 2, -w * (.5 + foot), w, w)
	if white > 0:
		pen.shader(flat_look.get_rid())
		pen.part(sheet, part, -w / 2, -w * (.5 + foot), w, w, Color(glow, white))
	pen.shader(RID())
	pen.restore()


## The warning follows the real countdown, so the picture never lies about when it strikes.
func mob_cell(e: Foe, wind: float) -> int:
	if e.fallen >= 0:
		return DROP + mini(11, int(e.fallen * 12))
	if wind > 0:
		return WARN + mini(7, int(wind * 11))
	if e.rush:
		return STRIKE + 2
	var since := time - e.struck
	if since >= 0 and since < .74:
		return STRIKE + mini(11, int(since * 16))
	if walking(e):
		# Each enemy starts its steps at its own point of the loop, so a crowd does not march in step.
		return WALK + posmod(int(e.stride * 8) + hash(e.get_instance_id()), 8)
	return IDLE + int((time + e.full * .37 + e.side * .2) * 8) % 12


## An enemy walks while its stride grows and it really goes somewhere. The note lives on the enemy as a
## picture-only meta value [stride, x, y, when it last stepped], so the rules never see it.
func walking(e: Foe) -> bool:
	if e.dazed > 0:
		return false
	if not e.has_meta("walk"):
		e.set_meta("walk", [e.stride, e.x, e.y, -9.0])
	var m: Array = e.get_meta("walk")
	if e.stride != m[0]:
		if absf(e.x - m[1]) + absf(e.y - m[2]) > .01:
			m[3] = time
		m[0] = e.stride
		m[1] = e.x
		m[2] = e.y
	var gap: float = time - m[3]
	return gap >= 0 and gap < WALK_HOLD


## Which picture the hero shows in a fight.
func hero_cell() -> int:
	if demise.size():
		return FALL + clampi(int((ui_time - demise.t - .1) * 12), 0, 15)
	if drag:
		return WIND + clampi(int(hypot(drag.b.x - drag.a.x, drag.b.y - drag.a.y) / 100 * 6), 0, 5)
	var flying := dash != null
	if flying != was_dashing:
		was_dashing = flying
		if flying:
			fly_from = time
		else:
			back_from = time
	if flying:
		return FLY + clampi(int((time - fly_from) * 30), 0, 4)
	var since := time - back_from
	if since >= 0 and since < .36:
		return BACK + int(since * 25)
	return IDLE + int(time * 8) % 12


## Two rounds of standing still, then the toy shows off.
func menu_cell(show_off := true) -> int:
	if not show_off:
		return int(ui_time * 8) % 12
	var t := fmod(ui_time, 4.6)
	return int(t * 8) % 12 if t < 3 else TRICK + mini(15, int((t - 3) * 10))


# The rail. Its inner face is the line a dash bounces off.

static func _ring(at: Vector2, along: Vector2, half: float, wide: float, round_by: float, inset: float, z: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var side := Vector2(-along.y, along.x)
	var r := maxf(.5, round_by - inset)
	for i in 4:
		var sx := -1.0 if i == 1 or i == 2 else 1.0
		var sy := -1.0 if i >= 2 else 1.0
		for j in 4:
			var v := Vector2.from_angle(PI / 2 * (i + j / 3.0)) * r
			var q := along * (sx * (half - inset - r) + v.x) + side * (sy * (wide - inset - r) + v.y)
			out.append(Vector2(at.x + q.x, at.y + q.y * DEPTH - z * RISE))
	return out


static func _hull(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var hull := Geometry2D.convex_hull(a + b)
	hull.remove_at(hull.size() - 1)
	return hull


func _solid(out: Pen.Stamp, at: Vector2, along: Vector2, half: float, wide: float, round_by: float, tall: float, color: Color) -> void:
	var foot := _ring(at, along, half, wide, round_by, 0, 0)
	var brow := _ring(at, along, half, wide, round_by, 0, tall - 3)
	var top := _ring(at, along, half, wide, round_by, 1.1, tall - .9)
	var flat := _ring(at, along, half, wide, round_by, 2.8, tall)
	out.add(_hull(foot, brow), color * wall_shade())
	out.add(_hull(brow, top), color * wall_shade().lerp(Color.WHITE, .35))
	out.add(top, color.lightened(.22))
	out.add(flat, color)


func _rail(tones: Array) -> Array:
	var shade := Pen.Stamp.new()
	var body := Pen.Stamp.new()
	var parts := []
	var n := 0
	for i in edges.size():
		var w := edges[i]
		# Work on the ground, where nothing is squashed.
		var a := Vector2(w.x, w.y / DEPTH)
		var b := Vector2(w.u, w.v / DEPTH)
		var d := b - a
		var along := d.normalized()
		var out := Vector2(along.y, -along.x)
		var count := maxi(1, roundi(d.length() / 43.5))
		# One soft shadow under the whole side, so the blocks do not stain each other.
		var foot := _ring(Vector2((w.x + w.u) / 2, (w.y + w.v) / 2) + Vector2(out.x, out.y * DEPTH) * RAIL_WIDE / 2, along, d.length() / 2, RAIL_WIDE / 2, 3, 0, 0)
		var cast := PackedVector2Array()
		for q in foot:
			cast.append(q + Vector2(7, 3.5))
		shade.add(_hull(foot, cast), Color(.2, .12, .34, .42))
		for j in count:
			parts.append([a + d * ((j + .5) / count) + out * RAIL_WIDE / 2, along, d.length() / count / 2 - .6, RAIL_WIDE / 2, 3.0, RAIL_TALL, tones[n % 2]])
			n += 1
		var before := edges[i - 1]
		var last := Vector2(before.u - before.x, (before.v - before.y) / DEPTH).normalized()
		var corner := (out + Vector2(last.y, -last.x)).normalized()
		parts.append([a + corner * RAIL_WIDE * .62, Vector2.RIGHT, 10.2, 10.2, 10.2, 22.0, tones[2]])
	parts.sort_custom(func(p1: Array, p2: Array) -> bool: return p1[0].y < p2[0].y)
	for o in parts:
		_solid(body, Vector2(o[0].x, o[0].y * DEPTH), o[1], o[2], o[3], o[4], o[5], o[6])
	return [shade, body]


func draw_rail() -> void:
	var set_now: Array = []
	if morph.is_empty():
		if not rails.has(field):
			rails[field] = _rail(RAILS[field].map(func(c: String) -> Color: return Color.html(c)))
		set_now = rails[field]
		for o: Pen.Stamp in set_now:
			pen.stamp(o)
		return
	var k := morph_ease()
	var tones := []
	for i in 3:
		tones.append(Color.html(RAILS[morph.from][i]).lerp(Color.html(RAILS[field][i]), k))
	for o: Pen.Stamp in _rail(tones):
		pen.mesh_once(o)
