extends "res://src/toys.gd"
## Pictures: sprites, props, shields, icons and the arena itself.

const FRAMES := 6
const CELL := 256.0
const MAPS := ["forest", "desert", "sky", "sea", "autumn", "night"]
const SOLID := "#63b4f4"
const STILL := ["home", "ready", "shop", "board", "pause", "lost"]
const ELEMENT := ["#93e6c6", "#ff9167", "#e7a9e6", "#9bcdf4", "#ffa978", "#a2e6b6", "#88ebdd", "#ffd571", "#d8afff", "#ffc15e", "#c0b2ff", "#8ad5ff", "#ff9a83", "#ffe884", "#ffe2af"]

## Cut from the same crystal as the shards: dark rim, lit upper left, shaded lower right.
const HEART := [
	["#4a1230", 0, -6.4, 4, -10.4, 8.4, -10.4, 12.4, -6.4, 12.4, -.8, 0, 12.4, -12.4, -.8, -12.4, -6.4, -8.4, -10.4, -4, -10.4],
	["#ff5f7f", 0, -3.8, 4.7, -8.5, 7.6, -8.5, 10.5, -5.6, 10.5, -1.5, 0, 9.8, -10.5, -1.5, -10.5, -5.6, -7.6, -8.5, -4.7, -8.5],
	["#ff9aae", -10.5, -5.6, -7.6, -8.5, -4.7, -8.5, 0, -3.8, 0, 1.4, -5.6, -1.6],
	["#ffe3e6", -10.5, -5.6, -7.6, -8.5, -4.7, -8.5, -5.6, -4.2],
	["#ffc1cb", -10.5, -5.6, -5.6, -4.2, -5.6, -1.6, -10.5, -1.5],
	["#ff8299", 4.7, -8.5, 7.6, -8.5, 10.5, -5.6, 5.6, -4.2],
	["#d93462", 10.5, -5.6, 10.5, -1.5, 0, 9.8, 0, 1.4, 5.6, -1.6, 5.6, -4.2],
	["#b3224f", 10.5, -1.5, 0, 9.8, 0, 5.4]]
const MAGNET := [
	["#12304f", -12, -11, -2.6, -11, -2.6, 1, -1.2, 2.6, 1.2, 2.6, 2.6, 1, 2.6, -11, 12, -11, 12, 3, 6.2, 11, -6.2, 11, -12, 3],
	["#3f9df0", -10.2, -9.2, -4.4, -9.2, -4.4, 1.6, -2, 4.4, 2, 4.4, 4.4, 1.6, 4.4, -9.2, 10.2, -9.2, 10.2, 2.4, 5.3, 9.2, -5.3, 9.2, -10.2, 2.4],
	["#8fd0ff", -10.2, -4.4, -7.3, -4.4, -7.3, 2, -3.6, 6.8, -5.3, 9.2, -10.2, 2.4],
	["#6ab9fb", -7.3, -4.4, -4.4, -4.4, -4.4, 1.6, -2, 4.4, -3.6, 6.8, -7.3, 2],
	["#1f6fc0", 10.2, -4.4, 7.3, -4.4, 7.3, 2, 3.6, 6.8, 5.3, 9.2, 10.2, 2.4],
	["#2a7fd2", -3.6, 6.8, 3.6, 6.8, 5.3, 9.2, -5.3, 9.2],
	["#fffdf0", -10.2, -9.2, -4.4, -9.2, -4.4, -4.4, -10.2, -4.4], ["#ffe6a8", -7.3, -9.2, -4.4, -9.2, -4.4, -4.4, -7.3, -4.4],
	["#fff3cf", 4.4, -9.2, 10.2, -9.2, 10.2, -4.4, 4.4, -4.4], ["#e8b768", 7.3, -9.2, 10.2, -9.2, 10.2, -4.4, 7.3, -4.4]]

## Each row is a hand-drawn 12 pixel inventory sprite. h takes the augment's colour.
const RELICS := {
	8: [".....www...", "....whhhw..", "..wwwhaha..", ".whhhwhhh..", ".whahwwhh..", ".whhhhw.h..", ".whhhhw....", ".hh.h.h...."],
	11: ["...www.....", "..whhhw....", "..whhhw....", "...aaa.....", "......ww...", "..yy.wyyw..", ".yyy.wyyw..", "......aa..."],
	12: [".....y.....", "...wwwww...", "..whhyhhw..", "..wh.y.hw..", ".yyyyyyyyy.", "..wh.y.hw..", "..whhyhhw..", "...wwwww...", ".....y....."],
	13: [".....y.....", "....yyy....", ".wwwwywwww.", "..whhhhhw..", "...whhhw...", "..whhyhhw..", "..wha.ahw..", ".wa.....aw."],
	14: [".....w.....", ".....ww....", "....whw....", "..w.whhw...", "..whhhhw.w.", ".whhyyhhhw.", ".whyyyyhhw.", ".ahyyyyhha.", "..ahyyhha..", "...aaaaa..."],
	0: ["...........", "..www...ww.", "..wha...hw.", "...ahh.hh..", "....ahhh...", ".....ah....", "....hha....", "...hha.....", "..hha......", ".hha.......", "..........."],
	1: ["....y......", "....yw...y.", "...yww..yy.", "..ywhhyhy..", "y.hwhhhhy..", "yhwhwwwyhh.", ".hhhwwwhhy.", ".ahhwyhhha.", "..ahhhhha..", "...aaaaa...", "..........."],
	2: [".....w.....", "....www....", ".....w.....", ".y.wwwww.y.", "yy.whhhw.yy", ".y.whhhw.y.", "...waaaw...", ".....w.....", "....www....", ".....w....."],
	3: ["........whh", "......whhh.", "....wwhhh..", "...whhhh.w.", "..whhhh.h..", ".wwwhha....", "wyywwah....", "yhyywa.....", "yhhya......", ".yya.......", "..........."],
	5: [".....www...", "....wwwwh..", "...wwhwhha.", "....whhhaa.", "....yhaaa..", "...yy.aa...", "..yy.......", ".yy....y...", "yy...yyyyy.", ".......y..."],
	7: ["...wyy.....", "....yhyy...", ".ww.yhhhy..", "..wyyhhha..", "...whhhha..", "...whhhhaa.", "..hhhaahhh.", "..aaahhhhh.", "..yyyyyyyy.", "..aaaaaaaa.", "..........."],
	9: [".......h...", "..w....wh..", "..ww...h...", "..whw..hhh.", "..whhw...h.", "..whhhw..h.", "..whhhwa...", "..whhwa....", "..whwa.....", "..wwa......", "..wa......."],
	10: ["....www....", "..wwhhhww..", "wwhhhyhhhww", "whhayyyahhw", "whahhyhhahw", "whahhyhhahw", ".whahyhahw.", ".awhahhhwa.", "..awhhhwa..", "...awhwa...", "....awa...."],
	"cup": ["..yyyyyyy..", "yywyyyyyayy", "y.wyyyyya.y", "y.wyyyyya.y", ".yywyyyaay.", "...yyyyy...", "....yay....", "....yay....", "...aaaaa...", "..aaaaaaa.."],
	"dash": [".....w.....", "....www....", "...wwhww...", "..wwhhhww..", ".wwhhhhhaa.", "....hhh....", "....hha....", "...........", "....hhh....", "....aaa....", "..........."],
	"skip": ["..w........", "..awwwhh...", "..awwhhhhh.", "..awhhhhhh.", "..ahhhhhhh.", "..ahhhh.aa.", "..a........", "..a........", "..a........", ".aaa.......", "..........."],
	"gold": ["...yyyyy...", "..ywwyyya..", ".ywyyyyyya.", ".ywyyayyya.", ".yyyyayyya.", ".yyyyayyya.", ".yyyyayyya.", ".yyyyyyyaa.", "..yyyyyaa..", "...aaaaa...", "..........."],
	"sound": ["...........", ".....w.....", "....ww..w..", "...www...w.", ".wwwww.w.w.", ".wwwww.w.w.", ".wwwww.w.w.", "...www...w.", "....ww..w..", ".....w.....", "..........."],
	"music": ["...........", "....wwwwww.", "....wwwwww.", "....w....w.", "....w....w.", "....w....w.", "....w....w.", "..www..www.", ".wwww.wwww.", ".wwww.wwww.", "..ww...ww.."],
	"score": [".....w.....", "....wwh....", "....whh....", "wwwwwhhhhha", ".wwhhhhhha.", "..whhhhha..", "..whhhhha..", ".wwhhahhha.", ".whaa.aaha.", ".a.......a.", "..........."]}

## Where the crab robot holds its claws, from its middle.
const CRAB_REACH := 26.0
const CRAB_LIFT := 12.0
const SHIELDS := {
	6: {"r": 30.0, "tall": 27.0, "lift": 3.0, "thick": 4.0, "rim": [226, 238, 246], "face": [74, 128, 186], "mark": [255, 209, 104], "edge": "#1d2c47"},
	4: {"r": 47.0, "tall": 41.0, "lift": 7.0, "thick": 6.0, "rim": [250, 199, 96], "face": [176, 48, 66], "mark": [255, 232, 164], "edge": "#3b1626"}}

var sprites := {}
var arenas: Array[Texture2D] = []
var pillar_art: Texture2D
var pond_art: Texture2D
var outline_look: ShaderMaterial
var stamps := {}


static func picture_at(path: String) -> Texture2D:
	for ext in [".webp", ".png"]:
		if ResourceLoader.exists(path + ext):
			return load(path + ext)
	push_error("missing art: " + path)
	return null


## Pixel art keeps hard edges without a separate canvas item.
static func crisp(texture: Texture2D) -> CanvasTexture:
	var out := CanvasTexture.new()
	out.diffuse_texture = texture
	out.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return out


func load_art() -> void:
	read_toon()
	for id in FOE_ART:
		if id and not MOBS.has(id):
			sprites[id] = picture_at("res://art/units/" + id)
	for id in MAPS:
		arenas.append(picture_at("res://art/arenas/" + id))
	pillar_art = picture_at("res://art/toys/pillar")
	pond_art = picture_at("res://art/toys/pond")
	outline_look = ShaderMaterial.new()
	outline_look.shader = load("res://shaders/outline.gdshader")
	add_look = CanvasItemMaterial.new()
	add_look.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flat_look = ShaderMaterial.new()
	flat_look.shader = load("res://shaders/flat.gdshader")
	var isle: FontFile = load("res://fonts/GongGothicBold.woff")
	isle.fallbacks = [load("res://fonts/flash.woff")]
	pen.font = isle


static func fade(color: String, a: float) -> Color:
	return Color(Color.html(color), a)


func frame_of() -> int:
	return int((ui_time if mode in STILL else time) * 8) % FRAMES


## Enemies still use the stand-in cells. Toys on a menu play their own show.
func unit(id: String, x: float, y: float, size: float, flip := false) -> void:
	if TOYS.has(id):
		toy(id, menu_cell(mode != "lost"), x, y, size, flip, true)
		return
	if MOBS.has(id):
		mob(MOBS[id], IDLE + int(ui_time * 8) % 12, x, y + size * .32, size / 3.93, flip)
		return
	pen.save()
	pen.translate(x, y)
	if flip:
		pen.scale(-1, 1)
	pen.part(sprites[id], Rect2(frame_of() * CELL, 0, CELL, CELL), -size / 2, -size / 2, size, size)
	pen.restore()


func foe_sprite(e: Foe) -> String:
	return "boss_guard" if e.guard else "king_card" if e.mini and e.type == 9 else FOE_ART[e.type]


## How far an enemy is into its wind-up. 0 is idle, 1 is the moment of release.
func windup(e: Foe) -> float:
	if e.leap:
		return 0
	if e.swing:
		return clampf(1 - e.t / .65, 0, 1)
	if e.type == 2 or e.guard:
		return clampf(1 - e.t / .58, 0, 1)
	return clampf(1 - e.t / .9, 0, 1) if e.aim else 0.0


## White when it has just been hit. A stand-in also carries a red outline.
func draw_foe(e: Foe, flip: bool) -> void:
	var id := foe_sprite(e)
	if MOBS.has(id):
		var sheet: String = MOBS[id]
		var cell := mob_cell(e, windup(e))
		# A knocked top wobbles on its own short loop until it falls.
		if e.dizzy:
			sheet = "top_dizzy" if e.fallen < 0 else "top"
			cell = posmod(int(time * 8) + e.side * 3, 12) if e.fallen < 0 else cell
		if e.gold and e.blink <= .05:
			mob(sheet, cell, e.x, e.y + e.r * .8, e.r, flip, .62 + .1 * sin(time * 9), Color(1, .76, .12))
		else:
			mob(sheet, cell, e.x, e.y + e.r * .8, e.r, flip, .78 if e.blink > .05 else 0.0)
		return
	var size := e.r * 3.93
	var rim := 3.0 if e.mini or e.type == 4 else 2.0
	var m := rim / size
	var a := size / 2 + rim
	var left := -m
	var right := 1 + m
	if flip:
		left = 1 + m
		right = -m
	pen.shader(outline_look.get_rid())
	pen.textured(
		PackedVector2Array([Vector2(e.x - a, e.y - 4 - a), Vector2(e.x + a, e.y - 4 - a), Vector2(e.x + a, e.y - 4 + a), Vector2(e.x - a, e.y - 4 + a)]),
		PackedVector2Array([Vector2(left, -m), Vector2(right, -m), Vector2(right, 1 + m), Vector2(left, 1 + m)]),
		sprites[id], Color(.78 if e.blink > .05 else 0.0, m, frame_of() / 8.0, pen.alpha))
	pen.shader(RID())


func hero_art(x: float, y: float, size: float, flip := false) -> void:
	toy(CAST[hero][1], hero_cell(), x, y, size, flip)


## The hero's shape in one flat colour.
func shade_hero(color: String, a: float, size: float) -> void:
	toy(CAST[hero][1], hero_cell(), 0, 0, size, false, false, fade(color, a))


func diamond(x: float, y: float, r: float, color: Variant) -> void:
	var d := r * sqrt(2)
	pen.convex(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y), Vector2(x, y + d), Vector2(x - d, y)]), color)


func star(x: float, y: float, r: float, a: float, color: Variant, edge: Variant = null) -> void:
	if r <= 0:
		return
	var points := PackedVector2Array()
	for j in 10:
		points.append(Vector2(x, y) + Vector2.from_angle(a + j * PI / 5 - PI / 2) * r * (.48 if j % 2 else 1.0))
	if edge != null:
		pen.stroke(points, edge, r * .26, true)
	pen.shape(points, color)


func glint(x: float, y: float, r: float, color: Variant) -> void:
	if r <= 0:
		return
	var points := PackedVector2Array([Vector2(0, -1), Vector2(.21, -.21), Vector2(.77, 0), Vector2(.21, .21), Vector2(0, 1), Vector2(-.21, .21), Vector2(-.77, 0), Vector2(-.21, -.21)])
	pen.shape(Transform2D(0, Vector2(r, r), 0, Vector2(x, y)) * points, color)


## A block with a lit top and a darker face below it.
func tile(x: float, y: float, w: float, h: float, z: float, top: String, face: String, edge := "#ffffff24") -> void:
	pen.rect(x, y + z, w, h, face)
	pen.rect(x, y, w, h, top)
	pen.rect(x, y, w, 1.5, edge)
	pen.rect(x, y, 1.5, h, edge)
	pen.rect(x + w - 2, y, 2, h + z, "#00000018")


func block(x: float, y: float, w: float, top: String, face: String) -> void:
	w = maxf(1, w)
	pen.rect(x - w / 2, y - w / 2 + w * .35, w, w, face)
	pen.rect(x - w / 2, y - w / 2, w, w, top)


func solid_box(x: float, y: float, w: float, h: float) -> void:
	pen.box(x, y, w, h, 1, null, SOLID, 4)


func footing(x: float, y: float, r: float, big := false) -> void:
	pen.oval(x + 3, y + r * .81, r * .95, r * .3, "#10282385")
	if big:
		pen.rect(x - 17, y + 14, 34, 5, "#f4c75555")


func pedestal(id: String, x: float, y: float, on: bool) -> void:
	pen.oval(x, y + 21, 23, 6, "#0d231f80")
	var s := 70.0
	toon("toys/" + id + "_face")
	pen.picture(toy_face(id), x - s / 2, y + 22 - s * .87 + (2 * sin(ui_time * 5) if on else 0.0), s, s)
	pen.shader(RID())


func chest(x: float, y: float) -> void:
	pen.save()
	pen.translate(x, y)
	tile(-14, -9, 28, 14, 6, "#b56132", "#743522")
	tile(-14, -12, 28, 6, 4, "#eea04d", "#a84428")
	for d in [-11, 6]:
		tile(d, -12, 5, 19, 3, "#ffda72", "#dd852f")
	tile(-3, -4, 6, 6, 2, "#fff4aa", "#c07b29")
	pen.rect(-1, -3, 2, 4, "#663c26")
	pen.restore()


func _cut(facets: Array, turn := 0.0) -> Pen.Stamp:
	var out := Pen.Stamp.new()
	for facet in facets:
		out.add(Transform2D(turn, Vector2.ZERO) * pen.points_of(facet.slice(1)), Color.html(facet[0]))
	return out


func stamp_of(key: String) -> Pen.Stamp:
	if stamps.has(key):
		return stamps[key]
	var out: Pen.Stamp
	if key == "heart":
		out = _cut(HEART)
	elif key == "magnet":
		out = _cut(MAGNET, -.3)
	elif key.begins_with("half"):
		# One side of the heart, broken along a zigzag.
		var d := 1.0 if key == "half1" else -1.0
		var side := PackedVector2Array([Vector2(0, -14), Vector2(2.7, -6.3), Vector2(-2.7, -1.4), Vector2(2.7, 4.2), Vector2(0, 14), Vector2(d * 17, 14), Vector2(d * 17, -14)])
		out = Pen.Stamp.new()
		for facet in HEART:
			for piece in Geometry2D.intersect_polygons(pen.points_of(facet.slice(1)), side):
				out.add(piece, Color.html(facet[0]))
	else:
		var style := int(key)
		out = _cut([["#153f32", 0, -9, 7, -1, 0, 10, -7, -1], [["#a9ed43", "#70ec79", "#a5f96e"][style], 0, -7, 5, -1, 0, 8, -5, -1],
			["#eaff94", 0, -7, 5, -1, -5, -1], ["#fffff0", 0, -7, 0, -1, -5, -1], ["#2ba95f", 0, 8, 0, -1, 5, -1]], (style - 1) * .18)
	stamps[key] = out
	return out


func put(key: String, x: float, y: float, r: float) -> void:
	pen.stamp(stamp_of(key), Transform2D(Vector2(r / 14, 0), Vector2(0, r / 14), Vector2(x, y)))


func shard(g: Gem, x: float, y: float, scale := 1.0) -> void:
	vfx("gem", x, y + 5, time + g.x * .01, 0, (1.15 if g.v > .25 else .95) * scale)


## "flat" is the drawn look. "toy" builds the UI from rendered toy plastic parts in art/ui/kit.
var ui_skin := "flat"
var kit_parts := {}


func kit_part(id: String) -> Array:
	if not kit_parts.has(id):
		var tex: Texture2D = load("res://art/ui/kit/%s.webp" % id)
		kit_parts[id] = [tex, Rect2(tex.get_image().get_used_rect())]
	return kit_parts[id]


## A rendered bar or button stretched sideways: the round ends keep their shape.
func kit_bar(id: String, x: float, y: float, w: float, h: float, tint := Color.WHITE) -> void:
	var o := kit_part(id)
	var r: Rect2 = o[1]
	var cap_src := r.size.y * .56
	var cap := minf(cap_src * h / r.size.y, w / 2)
	var src_cap := cap * r.size.y / h
	pen.part(o[0], Rect2(r.position.x, r.position.y, src_cap, r.size.y), x, y, cap, h, tint)
	pen.part(o[0], Rect2(r.position.x + src_cap, r.position.y, r.size.x - 2 * src_cap, r.size.y), x + cap, y, w - 2 * cap, h, tint)
	pen.part(o[0], Rect2(r.end.x - src_cap, r.position.y, src_cap, r.size.y), x + w - cap, y, cap, h, tint)


## A rendered panel stretched both ways: the corners keep their shape.
func kit_panel(id: String, x: float, y: float, w: float, h: float, corner: float, tint := Color.WHITE) -> void:
	var o := kit_part(id)
	var r: Rect2 = o[1]
	var c := minf(corner, minf(w, h) / 2)
	var s := r.size.x * .3
	var xs := [r.position.x, r.position.x + s, r.end.x - s, r.end.x]
	var ys := [r.position.y, r.position.y + s, r.end.y - s, r.end.y]
	var xd := [x, x + c, x + w - c, x + w]
	var yd := [y, y + c, y + h - c, y + h]
	for i in 3:
		for j in 3:
			pen.part(o[0], Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]), xd[i], yd[j], xd[i + 1] - xd[i], yd[j + 1] - yd[j], tint)


## A panel box: the drawn rounded box, or in the toy look a rendered tray.
func panel_box(x: float, y: float, w: float, h: float, r: float, fill: Variant = null, edge: Variant = null, thick := 1.0) -> void:
	if ui_skin != "toy":
		pen.box(x, y, w, h, r, fill, edge, thick)
		return
	var tone := Color.WHITE
	if edge is String and fill is String and (fill as String).length() == 9 and (fill as String).ends_with("3d"):
		tone = Color.html(edge).lerp(Color.WHITE, .78)
	kit_panel("card", x, y, w, h + 6, maxf(r * 1.3, 14), tone)


## Where each icon sits in the rendered toy icon sheet, 8 across.
## New augments borrow the closest picture until their own is modelled: 15 star, 16 burst, 17 clone, 18 coin, 19 weak spot, 20 perfect hit, 21 heart.
const ICON_CELLS := {0: 0, 1: 1, 2: 2, 3: 3, 5: 4, 7: 5, 8: 6, 9: 7, 10: 8, 11: 9, 12: 10, 13: 11, 14: 12,
	15: 3, 16: 1, 17: 6, 18: 15, 19: 10, 20: 11, 21: 20,
	"dash": 13, "skip": 14, "gold": 15, "sound": 16, "music": 17, "cup": 18, "chest": 19, "heart": 20, "score": 21}
var icon_sheet: Texture2D


func icon(k: Variant, x: float, y: float, color: String) -> void:
	if ICON_CELLS.has(k):
		if icon_sheet == null:
			icon_sheet = load("res://art/ui/icons.webp")
		var edge := icon_sheet.get_width() / 8.0
		var cell: int = ICON_CELLS[k]
		toon("ui/icons")
		@warning_ignore("integer_division")
		pen.part(icon_sheet, Rect2(cell % 8 * edge, cell / 8 * edge, edge, edge), x - 25, y - 25, 50, 50)
		pen.shader(RID())
		return
	pixel_icon(k, x, y, color)


## The old pixel drawing, kept for any icon the toy sheet lacks.
func pixel_icon(k: Variant, x: float, y: float, color: String) -> void:
	var key := "icon%s%s" % [k, color]
	if not stamps.has(key):
		var out := Pen.Stamp.new()
		var tones := {"h": Color.html(color), "a": Color.html("#73503a"), "w": Color.html("#fffbe3"), "y": Color.html("#ffc04a")}
		for shadow in [true, false]:
			for i in RELICS[k].size():
				var row: String = RELICS[k][i]
				for j in row.length():
					if row[j] == ".":
						continue
					if shadow:
						out.add_rect(j * 4 - 1, i * 4 - 1, 6, 6, Color.html("#15130f"))
					else:
						out.add_rect(j * 4, i * 4, 4, 4, tones[row[j]])
		stamps[key] = out
	pen.stamp(stamps[key], Transform2D(0, Vector2(roundf(x) - 22, roundf(y) - 22)))


static func lit(rgb: Array, k: float) -> Color:
	return Color(clampf(rgb[0] * k / 255, 0, 1), clampf(rgb[1] * k / 255, 0, 1), clampf(rgb[2] * k / 255, 0, 1))


## A curved shield standing upright on the ground circle around its owner.
## The wall is cut into plates. Plates facing away show their wooden back and are drawn behind the owner.
func shield_art(e: Foe, front: bool) -> void:
	if e.guard or e.type == 6:
		if (sin(e.angle) >= 0) == front:
			var side := posmod(roundi(e.angle / TAU * SHIELD_TURNS), SHIELD_TURNS)
			var reach := 47.0 if e.guard else CRAB_REACH
			mob("king_shield" if e.guard else "crab_shield", side, e.x + reach * cos(e.angle), e.y + reach * sin(e.angle) * (1.0 if front else .72) + (16.0 if e.guard else CRAB_LIFT), e.r)
		return
	var kit: Dictionary = SHIELDS[e.type]
	var r: float = kit.r
	var n := 8
	# Height runs 0 to 1. The top edge crowns and the bottom closes to a point.
	var top := func(u: float) -> float: return 1 - .13 * u * u
	var foot := func(u: float) -> float: return .34 * pow(absf(u), 1.7)
	var at := func(u: float, v: float, d := 0.0) -> Vector2:
		var t := e.angle + u * SHIELD_SPAN
		var s := sin(t)
		# The far side sits a little closer, so it never floats off the owner's head.
		return Vector2(e.x + (r - d) * cos(t), e.y + (r - d) * s * (.72 if s < 0 else 1.0) - kit.lift - v * kit.tall)
	# A hair of overlap hides the seams between plates.
	var quad := func(u: float, w: float, low0: float, low1: float, high0: float, high1: float, color: Color, d := 0.0) -> void:
		pen.shape(PackedVector2Array([at.call(u, low0, d), at.call(w + .02, low1, d), at.call(w + .02, high1, d), at.call(u, high0, d)]), color)
	var plates := []
	for i in n:
		var u := -1 + 2.0 * i / n
		var w := u + 2.0 / n
		var t := e.angle + (u + w) / 2 * SHIELD_SPAN
		if (sin(t) >= 0) == front:
			plates.append([u, w, t])
	if plates.is_empty():
		return
	plates.sort_custom(func(a: Array, b: Array) -> bool: return sin(a[2]) < sin(b[2]))
	for o in plates:
		for d in [0.0, kit.thick]:
			pen.stroke(PackedVector2Array([at.call(o[0], foot.call(o[0]), d), at.call(o[1], foot.call(o[1]), d), at.call(o[1], top.call(o[1]), d), at.call(o[0], top.call(o[0]), d)]), kit.edge, 3.5, true)
	for o in plates:
		var u: float = o[0]
		var w: float = o[1]
		var f0: float = foot.call(u)
		var f1: float = foot.call(w)
		var t0: float = top.call(u)
		var t1: float = top.call(w)
		# Key light from the upper left.
		var light := .86 - .26 * cos(o[2]) + .1 * sin(o[2])
		if front:
			quad.call(u, w, f0, f1, t0, t1, lit(kit.rim, light))
			if absf(u + w) / 2 <= 1 - 1.5 / n:
				quad.call(u, w, f0 + .13, f1 + .13, t0 - .11, t1 - .11, lit(kit.face, light))
				quad.call(u, w, .52, .52, t0 - .11, t1 - .11, lit(kit.face, light * 1.2))
		else:
			quad.call(u, w, f0, f1, t0, t1, lit([134, 88, 58], light), kit.thick)
			quad.call(u, w, .52, .52, .66, .66, lit([84, 52, 42], light), kit.thick)
		pen.shape(PackedVector2Array([at.call(u, t0), at.call(w + .02, t1), at.call(w + .02, t1, kit.thick), at.call(u, t0, kit.thick)]), lit(kit.rim, 1.12))
	# The emblem wraps round the middle plates, so it narrows as the shield turns.
	if front and sin(e.angle) > .12:
		pen.shape(PackedVector2Array([at.call(0, .86, -1), at.call(.3, .55, -1), at.call(0, .2, -1), at.call(-.3, .55, -1)]), kit.edge)
		var inner := [at.call(0, .78, -1), at.call(.21, .55, -1), at.call(0, .29, -1), at.call(-.21, .55, -1)]
		for i in 4:
			pen.shape(PackedVector2Array([inner[i], inner[(i + 1) % 4], at.call(0, .55, -1)]), lit(kit.mark, [.92, .72, .84, 1.1][i]))


## The open side, where a hit counts.
func weak_spot(x: float, y: float) -> void:
	vfx("weak", x, y, ui_time, 0, 1.2)


# Toy effects from art/vfx/toy (tools/pack_vfx.cjs). Each has a body and a glow the ground gets first.

const VFX := preload("res://art/vfx/toy/list.gd").LIST
const VFX_FPS := 24.0
var vfx_sheets := {}
var add_look: CanvasItemMaterial


func vfx_sheet(id: String) -> Array:
	if not vfx_sheets.has(id):
		vfx_sheets[id] = [load("res://art/vfx/toy/%s.webp" % id), load("res://art/vfx/toy/%s_light.webp" % id)]
	return vfx_sheets[id]


## Draws effect id t seconds after it began. a turns the ones that fly along +x, k scales it.
## False once a one-off effect is over.
func vfx(id: String, x: float, y: float, t: float, a := 0.0, k := 1.0) -> bool:
	var o: Dictionary = VFX[id]
	var n: int = o.frames
	var f := floori(t * VFX_FPS)
	if o.loop:
		f = posmod(f, n)
	elif t < 0 or f >= n:
		return false
	var pair := vfx_sheet(id)
	var cell: float = (pair[0] as Texture2D).get_height()
	var w: float = o.game * k
	var from := Rect2(f * cell, 0, cell, cell)
	pen.save()
	pen.translate(x, y)
	if o.aim:
		pen.rotate(a)
	pen.shader(add_look.get_rid())
	pen.part(pair[1], from, -w * o.ox, -w * o.oy, w, w)
	pen.shader(RID())
	pen.part(pair[0], from, -w * o.ox, -w * o.oy, w, w)
	pen.restore()
	return true


func draw_map(index: int) -> void:
	toon("arenas/" + MAPS[index])
	pen.picture(arenas[index], 0, 0, W, H)
	pen.shader(RID())


## The floor: backdrop and the block rail.
func board_floor() -> void:
	# While the arena bends, the next backdrop fades in over the last one.
	var k := 1.0 if morph.is_empty() else morph_ease()
	var from: int = field if morph.is_empty() else morph.from
	draw_map(from)
	if morph.size():
		pen.save()
		pen.alpha = k
		draw_map(field)
		pen.restore()
	floor_dress(field if k > .5 else from)
	draw_rail()


## Each floor's light board squares, ground marks and drifting cloud shadows.
## Tints per map: board square, ground mark, its darker side, cloud shadow.
const DRESS := [
	["#ffffff12", "#5f9a3e", "#3f7a2c", "#1d3a1c14"],
	["#ffffff14", "#c99a52", "#a87a3a", "#5a3a1814"],
	["#ffffff16", "#ffffff", "#c9b6ec", "#5a4a9010"],
	["#ffffff12", "#ffffff", "#5fb6c4", "#1a4a6014"],
	["#ffffff12", "#5f9a6a", "#d98a4a", "#2a3a2014"],
	["#ffffff0e", "#fff4c2", "#a99ae0", "#10103010"]]
const SQUARE_W := 44.0
const SQUARE_H := 39.0
var dress_marks := {}


## A fixed pseudo random value, so the dressing never touches the game's own random numbers.
func _hash(n: float) -> float:
	return fposmod(sin(n * 127.1 + 311.7) * 43758.5453, 1.0)


func _floor_shape() -> PackedVector2Array:
	var points := PackedVector2Array()
	for e in edges:
		points.append(Vector2(e.x, e.y))
	return points


func _ground_marks(f: int) -> Array:
	if dress_marks.has(f):
		return dress_marks[f]
	var list := []
	for i in 26:
		var x := 50 + _hash(i * 3.1 + f) * 320
		var y := 150 + _hash(i * 7.7 + f * 2) * 500
		# The middle stays clear, where the fight happens.
		if absf(x - 210) < 70 and absf(y - 400) < 110:
			continue
		list.append([x, y, _hash(i * 1.9 + f * 5)])
	dress_marks[f] = list
	return list


func floor_dress(f: int) -> void:
	var tint: Array = DRESS[f]
	var shape := _floor_shape()
	var inside := func(x: float, y: float) -> bool: return shape.size() < 3 or Geometry2D.is_point_in_polygon(Vector2(x, y), shape)
	# Board squares, like the printed board the arena stands on.
	for col in 8:
		for row in 14:
			if (col + row) % 2:
				continue
			var x := 34 + col * SQUARE_W
			var y := 128 + row * SQUARE_H
			if inside.call(x + 2, y + 2) and inside.call(x + SQUARE_W - 2, y + 2) and inside.call(x + 2, y + SQUARE_H - 2) and inside.call(x + SQUARE_W - 2, y + SQUARE_H - 2):
				pen.box(x, y, SQUARE_W, SQUARE_H, 0, tint[0])
	# A few ground marks, never in a ring and never in the middle.
	for o in _ground_marks(f):
		if not inside.call(o[0], o[1]):
			continue
		var x: float = o[0]
		var y: float = o[1]
		var h: float = o[2]
		match f:
			0, 4:
				# Grass tufts, now and then a flower.
				for j in 3:
					var a := (j - 1) * .5
					pen.line(x + j * 4 - 4, y, x + j * 4 - 4 + sin(a) * 6, y - 7 + absf(j - 1) * 2, tint[2] if j != 1 else tint[1], 2.4)
				if h > .7:
					pen.disc(x + 7, y - 5, 2.6, "#fff4d6" if f == 0 else "#ffcf6a")
			1:
				pen.oval(x, y, 5 + h * 4, 3 + h * 2, tint[2])
				pen.oval(x - 1, y - 1, 4 + h * 4, 2.4 + h * 2, tint[1])
			2, 5:
				var twinkle := .5 + .5 * sin(time * 2.2 + h * 9)
				pen.save()
				pen.alpha = .35 + .5 * twinkle
				star(x, y, 3 + 2.5 * twinkle * h, 0, tint[1], tint[2])
				pen.restore()
			3:
				var drift := fposmod(time * 6 + h * 40, 40)
				pen.ring(x, y - drift * .6, 2.4 + h * 2, "#ffffffaa", 1.6)
	# Cloud shadows drift slowly across the whole board.
	for i in 2:
		var span := 680.0
		var cx := -130 + fposmod(time * (9 + i * 4) + i * 300, span)
		var cy := 260 + i * 250
		pen.oval(cx, cy, 120 - i * 20, 46 - i * 6, tint[3])
		pen.oval(cx + 60, cy + 14, 76, 32, tint[3])


## Pillars, the pond and doors are objects, never part of a backdrop.
func board_things() -> void:
	for r in rocks:
		if r.barrier:
			continue
		if r.hw:
			pen.box(r.x - r.hw + 7, r.y + r.hh * .1, r.hw * 2 + 3, r.hh * .9 + 3, 8, "#331f576b")
			toon("toys/pillar")
			pen.picture(pillar_art, r.x - r.hw, r.y - r.hh, r.hw * 2, r.hh * 2)
			pen.shader(RID())
		else:
			pen.save()
			pen.translate(r.x, r.y)
			pen.scale(r.r / 82, r.r / 82)
			_pond()
			pen.restore()
	for g in gates:
		pen.save()
		pen.translate(g.x, g.y)
		pen.scale(g.r / 25, g.r / 25)
		pen.ring(0, 0, 29, "#493c32")
		pen.ring(0, 0, 25, "#e4b75b", 5)
		pen.ring(0, 0, 21, "#31535c")
		for i in 4:
			star(14 * cos(time + i * PI / 2), 14 * sin(time + i * PI / 2), 5, time, CREAM)
		pen.restore()


func _pond() -> void:
	pen.oval(7, 6, 82, 82, "#331f576b")
	toon("toys/pond")
	pen.picture(pond_art, -110, -110, 220, 220)
	pen.shader(RID())
	for o in [[-26, -6, 17], [18, 20, 13], [10, -27, 10]]:
		var shift := 3 * sin(time * 1.4 + o[0])
		var from := Vector2(o[0] - o[2] + shift, o[1])
		var to := Vector2(o[0] + o[2] + shift, o[1])
		var mid := Vector2(o[0] + shift, o[1] - 6)
		var wave := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			wave.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
		pen.stroke(wave, "#ffffff99", 4)
	for o in [[-34, 26, 1.0], [35, -12, .8]]:
		pen.save()
		pen.translate(o[0], o[1])
		pen.scale(o[2], o[2])
		var pad := PackedVector2Array([Vector2.ZERO])
		for i in 25:
			pad.append(Vector2.from_angle(lerpf(.35, TAU - .35, i / 24.0)) * 15)
		pen.stroke(pad, "#2b2138", 4, true)
		pen.convex(pad, "#7ed38d")
		pen.restore()


func draw_barrier() -> void:
	var t := barrier.t
	var up := barrier.up
	var owner := barrier.owner
	var parts := barrier.parts
	var h := roundf(22 * clampf(minf(3 - t, t) * 6, 0, 1))
	if not up:
		pen.dash = 4
		pen.gap = 6
		pen.line(owner.x, owner.y, parts[1].x, parts[1].y, "#dcc0ffa6", 2)
		pen.dash = 0
	for o in parts:
		pen.box(o.x - 19, o.y - 19, 38, 38, 3, "#20153199")
		if not up:
			pen.box(o.x - 19, o.y - 19, 38, 38, 3, null, "#dbacff", 2)
			pen.box(o.x - 19 * t, o.y - 19 * t, 38 * t, 38 * t, 3, null, "#efd4ff", 2)
			tile(o.x - 12, o.y - 5, 24, 9, 4, "#8667a8", "#594974")
			continue
		tile(o.x - 19, o.y - 9, 38, 21, 6, "#685880", "#372e52")
		tile(o.x - 16, o.y - h, 32, h + 7, 5, "#967ea5", "#4d405e")
		tile(o.x - 19, o.y - h - 10, 38, 20, 4, "#d8c5b1", "#675082")
		tile(o.x - 14, o.y - h - 7, 28, 14, 2, "#79649a", "#463258")
		diamond(o.x, o.y - h, 5, "#edd7ff")
	if up:
		solid_box(parts[0].x - 20, parts[0].y - h - 11, parts[-1].x - parts[0].x + 40, h + 30)
