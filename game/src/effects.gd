extends "res://src/art.gd"
## Feedback: burning paths, bounce bursts, attack poses, hits and the defeat sequence.
## Bursts run on field time, so aiming and hit stop freeze them.

const FLAME_W := 16.0
const FLAME_H := 26.0
const FIRE_LIFE := 2.2
const BUMP_R := 26.0
const BUMP_KINDS := ["wall", "enemy", "shield", "kill"]
const BUMPS := {
	"wall": {"life": .17, "cols": ["#f7ead0", "#e2cfa8", "#b89c76"], "chips": 3, "spread": 2.3, "reach": 20.0, "flat": .2},
	"enemy": {"life": .22, "cols": ["#fff7dc", "#ffdc83", "#f0a040"], "chips": 5, "spread": 1.9, "reach": 30.0, "flat": .27},
	"shield": {"life": .24, "cols": ["#f4fbff", "#b4d6ee", "#6f9cc4"], "chips": 4, "spread": 2.2, "reach": 26.0, "flat": .32},
	"kill": {"life": .36, "cols": ["#fffbe8", "#ffcf62", "#f58a34"], "chips": 11, "spread": 4.4, "reach": 46.0, "flat": .31}}
const SQUASH_TIME := .15
const ACT_LIFE := {"muzzle": .2, "ring": .3, "slash": .24, "blast": .55, "splash": .5, "warpOut": .32, "warpIn": .5, "dust": .36, "cut": .2, "heart": .75}
const DEATH_HOLD := .6
const DEATH_LAND := 1.02

var bumps: Array = []
var bump_seed := 0
var squash_age := 9.0
var squash_flat := 0.0
var squash_angle := 0.0
var act_seed := 0
var red_edge: Texture2D


## The same unordered number for the same input.
static func spot(n: float) -> float:
	n = sin(n * 127.1 + 11.7) * 43758.5453
	return n - floorf(n)


static func js_round(n: float) -> float:
	return floorf(n + .5)


func add_fx(kind: String, x: float, y: float) -> Fx:
	var o := Fx.new(x, y)
	o.kind = kind
	fx.append(o)
	return o


func sprite_effect(x: float, y: float, sheet: int, size: float) -> void:
	var o := add_fx("sheet", x, y)
	o.sheet = sheet
	o.size = size


func particles(x: float, y: float, col: String, n := 14) -> void:
	for i in n:
		var a: float = rnd.call() * TAU
		var v: float = 40 + rnd.call() * 160
		var o := add_fx("dot", x, y)
		o.vx = v * cos(a)
		o.vy = v * sin(a)
		o.col = col


func impact(x: float, y: float, n: int, color: String) -> void:
	var wave := add_fx("ring", x, y)
	wave.col = color
	wave.r = 32 + 8 * mini(5, n)
	for i in mini(22, 6 + n * 2):
		var a: float = TAU * rnd.call()
		var v: float = 95 + rnd.call() * 170
		var o := add_fx("spark", x, y)
		o.vx = v * cos(a)
		o.vy = v * sin(a)
		o.col = WHITE if i % 2 else color


# Burning path

## Flames are tall, so a vertical path needs wider gaps than a flat one.
func _plant_flames(trail: Fire) -> void:
	trail.planted = true
	var out := trail.flames
	var total := 0.0
	var k := 1 + trail.segs.size() * 7
	for s in trail.segs:
		total += s.d
	var run := 0.0
	var left := 5.0
	for s in trail.segs:
		while left < s.d and out.size() < 90:
			var u := left / s.d
			var dx := (s.b.x - s.a.x) / s.d
			var dy := (s.b.y - s.a.y) / s.d
			var off := (spot(k) - .5) * (9 + 9 * absf(dy))
			var x := js_round(s.a.x + (s.b.x - s.a.x) * u - dy * off)
			var y := js_round(s.a.y + (s.b.y - s.a.y) * u + dx * off)
			var roll := spot(k + .31)
			if not out.any(func(o: Dictionary) -> bool: return absf(o.x - x) < 8 and absf(o.y - y) < 8):
				out.append({"x": x, "y": y, "size": 1 if roll < .26 else 2 if roll < .58 else 3 if roll < .86 else 4,
					"style": int(spot(k + .57) * 3), "phase": spot(k + .73) * 8, "wait": .2 * (run + left) / total, "out": spot(k + .91) * .6})
			k += 1
			left += 10 + spot(k + .17) * 8 + 6 * absf(dy)
		left -= s.d
		run += s.d
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.y < b.y)


func draw_fire() -> void:
	if fires.is_empty():
		return
	pen.save()
	pen.alpha = .3 if drag else 1.0
	for trail in fires:
		if not trail.planted:
			_plant_flames(trail)
		var age := FIRE_LIFE - trail.t
		for f in trail.flames:
			# Flames grow and die by stepping through sizes.
			var size := mini(f.size, mini(floori((age - f.wait) / .045), floori((trail.t - f.out) / .09)))
			if size < 0:
				continue
			var frame := int(time * 12 + f.phase) % 8
			pen.part(flame_sheet, Rect2(frame * FLAME_W, (f.style * 5 + size) * FLAME_H, FLAME_W, FLAME_H), f.x - FLAME_W, f.y + 5 - FLAME_H * 2, FLAME_W * 2, FLAME_H * 2)
	pen.restore()


# Bounce bursts. The normal points from the surface to the player.

func bump(x: float, y: float, nx: float, ny: float, power: int, kind: String) -> void:
	bump_seed = (bump_seed + 17) % 997
	if bumps.size() >= 16:
		bumps.pop_front()
	bumps.append({"age": 0.0, "x": x, "y": y, "angle": atan2(ny, nx), "power": power, "kind": kind, "seed": bump_seed})
	squash_age = 0
	squash_angle = atan2(ny, nx)
	squash_flat = BUMPS[kind].flat + .012 * mini(power, 6)
	bump_sound(kind, power, x)


## Stretch along the dash, then one jelly wobble.
func launch(dx: float, dy: float) -> void:
	squash_age = 0
	squash_angle = atan2(dy, dx)
	squash_flat = -.2


func step_bumps(dt: float) -> void:
	# The contact frame holds through hit stop.
	if stun > 0:
		return
	for o in bumps:
		o.age += dt
	squash_age += dt


func reset_bumps() -> void:
	bumps.clear()
	squash_age = 9


## [angle, stretch along it, stretch across it]
func squash() -> Array:
	var t := squash_age / SQUASH_TIME
	# Flat on contact, one stretched overshoot, then rest.
	var k := squash_flat * cos(t * PI * 1.5) * pow(1 - t, .8) if t < 1 else 0.0
	return [squash_angle, 1 - k, 1 + k * .72]


func bump_art() -> void:
	for o in bumps:
		var kind: Dictionary = BUMPS[o.kind]
		if o.age >= kind.life:
			continue
		var t: float = o.age / kind.life
		var size := BUMP_R * 2
		var x := js_round(o.x)
		var y := js_round(o.y)
		var dir := (int(js_round(o.angle / TAU * 16)) + 16) % 16
		pen.part(bump_sheet, Rect2(dir * size, (BUMP_KINDS.find(o.kind) * 5 + int(t * 5)) * size, size, size), x - size, y - size, size * 2, size * 2)
		var extra := mini(o.power - 1, 5)
		var count: int = kind.chips + (0 if o.kind == "wall" else extra)
		var out := 1 - pow(1 - t, 2.4)
		for i in count:
			var h := spot(o.seed + i * 1.37)
			var g := spot(o.seed + i * 2.91)
			var a: float = o.angle + ((i + .5) / count - .5 + (h - .5) * .16) * kind.spread
			var d: float = 6 + (kind.reach + extra * 3) * (.45 + .75 * g) * out
			var w := 2 * ceilf((3 if g > .55 else 2) * (1 - t * .85))
			var px := x + 2 * js_round(cos(a) * d / 2)
			var py := y + 2 * js_round(sin(a) * d / 2)
			pen.rect(px - w / 2, py - w / 2 + 2, w, w, kind.cols[2])
			pen.rect(px - w / 2, py - w / 2, w, w, kind.cols[1 if i % 3 else 0])


# Attack telegraphs, releases and hits

func act(kind: String, x: float, y: float, extra := {}) -> void:
	if acts.size() >= 40:
		acts.pop_front()
	act_seed = (act_seed + 13) % 991
	var o := Act.new(x, y)
	o.kind = kind
	o.life = ACT_LIFE[kind]
	o.seed = act_seed
	o.age = -extra.get("delay", 0.0)
	for key in extra:
		if key != "delay":
			o.set(key, extra[key])
	acts.append(o)


func step_acts(dt: float) -> void:
	for o in acts:
		o.age += dt
	acts = acts.filter(func(o: Act) -> bool: return o.age < o.life)
	for o in corpses:
		o.age += dt
		var k := exp(-dt * 7)
		o.e.x += o.vx * dt
		o.e.y += o.vy * dt
		o.vx *= k
		o.vy *= k
		keep(o.e, 8)
		if o.age >= o.life:
			sprite_effect(o.e.x, o.e.y, 2, o.e.r * 4.4)
	corpses = corpses.filter(func(o: Corpse) -> bool: return o.age < o.life)


func cast_colour(e: Foe) -> String:
	if e.type == 4:
		return "#ffcf6a" if e.guard else "#c79bff"
	return KINDS[e.type][1] if KINDS.has(e.type) else "#ff9a6b"


## Crouch and tremble before an attack, snap forward on release.
func pose(e: Foe) -> Dictionary:
	var o := {"x": 0.0, "y": 0.0, "sx": 1.0, "sy": 1.0, "a": 1.0}
	var k := windup(e)
	# A toy winds up and snaps by itself.
	var own := MOBS.has(foe_sprite(e))
	if k:
		if not own:
			o.sx = 1 + .15 * k
			o.sy = 1 - .17 * k
		o.x = -5 * k * cos(e.angle) + (1.5 * sin(time * 75) if k > .5 else 0.0)
		o.y = -3 * k * sin(e.angle)
	if e.pop > 0:
		var u := e.pop / .2
		var s := sin(u * PI)
		if not own:
			o.sx = 1 - .13 * u
			o.sy = 1 + .2 * u
		o.x = 11 * s * cos(e.angle)
		o.y = 11 * s * sin(e.angle)
	if e.leap:
		var u := (1 - e.leap.t / WARP_TIME) ** 2
		o.sx = 1 - .88 * u
		o.sy = 1 + .5 * u
		o.a = 1 - .35 * u
	elif e.enter > 0:
		var u := e.enter / .22
		o.sx = 1 - .7 * u
		o.sy = 1 + .55 * u - .25 * sin((1 - u) * PI)
		o.a = 1 - .5 * u
	return o


## Sparks pulled into the body, then a glint on the last beat.
func cast_art(e: Foe) -> void:
	var k := windup(e)
	if not k:
		return
	var col := cast_colour(e)
	var n := 11 if e.type == 4 else 8 if e.mini else 6
	pen.save()
	pen.alpha = .75 * k
	pen.glow(e.x, e.y, e.r * 2, col + "cc")
	for i in n:
		var u := fmod(k * 2.4 + float(i) / n + spot(i + e.r), 1)
		var a := i * TAU / n + spot(i * 3.1) * .8 + u * .7
		var d := e.r * .5 + (1 - u) * (e.r + 24)
		var w := 2 + 3 * u
		var x := e.x + cos(a) * d - w / 2
		var y := e.y + sin(a) * d - w / 2
		pen.alpha = minf(1, u * 2) * minf(1, k * 3)
		pen.rect(x - 1, y - 1, w + 2, w + 2, "#2a1420")
		pen.rect(x, y, w, w, col if i % 3 else "#fff6da")
	pen.restore()


func cast_glint(e: Foe) -> void:
	var k := windup(e)
	if k < .74:
		return
	var s := (20 if e.type == 4 else 13) * sin((k - .74) / .26 * PI)
	glint(e.x + e.r * .45, e.y - e.r * .75, s + 3, "#5a2a1c")
	glint(e.x + e.r * .45, e.y - e.r * .75, s, "#fffbe6")


## A thrown bomb or flask lands exactly when the circle closes.
func lob_art(e: Foe, to: Pt = null) -> void:
	var k := windup(e)
	if k < .45:
		return
	if not to:
		to = e.aim
	var u := (k - .45) / .55
	var x := e.x + (to.x - e.x) * u
	var y := e.y + (to.y - e.y) * u
	var h := 66 * sin(u * PI) + 14 * (1 - u)
	pen.ring(x, y, 5 + 3 * u, "#12181b66")
	pen.save()
	pen.translate(x, y - h)
	pen.rotate(u * 7)
	if e.type == 8:
		tile(-7, -7, 14, 11, 3, "#cf8dff", "#7a3fb0")
		tile(-3, -4, 5, 4, 1, "#f3dcff", "#b77be6")
	else:
		tile(-8, -8, 16, 12, 4, "#7b52b8" if e.type == 4 else "#4b4058", "#241d30")
		tile(-5, -5, 5, 4, 1, "#b7a9cf", "#6a5b80")
		pen.rect(-2, -13, 4, 5, GOLD)
	pen.restore()
	if e.type != 8:
		glint(x + 3 * sin(u * 9), y - h - 12, 5 + 2 * sin(u * 40), "#ffd75c")


## Where the boss is about to appear.
func warp_mark(e: Foe) -> void:
	var q := e.leap
	var k := 1 - q.t / WARP_TIME
	var r := e.r + 13
	pen.save()
	pen.alpha = .35 + .5 * k
	pen.glow(q.x, q.y, 58, "#ffcf6a99")
	pen.alpha = 1
	pen.ring(q.x, q.y, r, "#2a142066")
	pen.ring(q.x, q.y, r, "#3b1626", 6)
	pen.ring(q.x, q.y, r, "#ffcf6a", 3, k)
	pen.ring(q.x, q.y, r * (1 - k) + 4, "#fff1c4", 2)
	for i in 6:
		var a := i * TAU / 6 + k * 2.4
		diamond(q.x + (r + 9) * cos(a), q.y + (r + 9) * sin(a), 4.5 * minf(1, k * 3), "#ffcf6a" if i % 2 else "#e5566a")
	var n := int(span(e, q) / 20)
	for i in range(1, n):
		if float(i) / n < k * 1.3:
			pen.alpha = .7 * (1 - float(i) / n * .5)
			diamond(e.x + (q.x - e.x) * i / n, e.y + (q.y - e.y) * i / n, 2.5, "#ffdf9c")
	pen.restore()


func act_art() -> void:
	var base := .2 if drag else 1.0
	for o in acts:
		if o.age < 0:
			continue
		var t := o.age / o.life
		var out := 1 - (1 - t) ** 3
		var x := o.x
		var y := o.y
		var col: String = o.col if o.col else GOLD
		pen.save()
		pen.alpha = base
		match o.kind:
			"muzzle":
				pen.translate(x, y)
				pen.rotate(o.a)
				var s := o.size * (1 - t)
				pen.poly([-4, -9 * s, 34 * s + 10 * out, 0, -4, 9 * s, -12 * s, 0], col)
				pen.poly([-2, -5 * s, 22 * s + 8 * out, 0, -2, 5 * s], "#fffbe6")
				for d in [-1, 1]:
					pen.poly([0, d * 3, 12 * s, d * 20 * s, 5 * s, d * 3], col)
			"ring":
				pen.alpha *= 1 - t
				pen.ring(x, y, o.r * (.45 + .75 * out), col, 9 * (1 - t) + 1)
				pen.ring(x, y, o.r * (.45 + .75 * out), "#fffbe6", 3 * (1 - t) + .5)
			"slash":
				# A crescent that opens across the swing.
				var open := minf(1, t * 2.6)
				var gone := clampf((t - .35) / .65, 0, 1)
				for layer in [[1.0, "#8c1f2a"], [.82, col], [.45, "#fffbe6"]]:
					var points := PackedVector2Array()
					for i in 13:
						points.append(Vector2(x, y) + Vector2.from_angle(o.a - 1.05 + 2.1 * i / 12 * open) * o.r)
					for i in range(12, -1, -1):
						var u := i / 12.0 * open
						var w: float = 30 * layer[0] * (1 - gone) * sin(maxf(.02, u) * PI * .96 + .06)
						points.append(Vector2(x, y) + Vector2.from_angle(o.a - 1.05 + 2.1 * u) * (o.r - w))
					pen.shape(points, layer[1])
			"blast":
				var r := o.r
				if t < .5:
					pen.alpha = base * (1 - t * 1.6)
					pen.ring(x, y, r * (.5 + .5 * out), o.col if o.col else "#ff9a3c")
					pen.ring(x, y, r * (.34 + .4 * out) * (1 - t), "#fff4c8")
				pen.alpha = base * (1 - t)
				pen.ring(x, y, r * (.6 + .48 * out), "#ffe0a0", 7 * (1 - t) + 1)
				for i in 14:
					var h := spot(o.seed + i * 1.7)
					var g := spot(o.seed + i * 3.3)
					var a := i * TAU / 14 + h * .4
					var d := r * (.25 + (.5 + .5 * g) * out)
					var smoke := i % 3 == 0
					pen.alpha = base * minf(1, (1 - t) * 2)
					block(x + cos(a) * d, y + sin(a) * d - (26 * t if smoke else 0.0), (17 if smoke else 11) * (1 - t * .75),
						"#8a7a86" if smoke else "#ffd062" if i % 2 else o.col if o.col else "#ff7c3c", "#4b4050" if smoke else "#a83a22")
			"splash":
				pen.alpha = base * (1 - t)
				pen.ring(x, y, 58 * out, "#d796ff", 6 * (1 - t) + 1)
				pen.alpha = base
				for i in 12:
					var h := spot(o.seed + i * 2.3)
					var a := i * TAU / 12 + h
					var d := (20 + 40 * h) * out
					block(x + cos(a) * d, y + sin(a) * d * .8 - 34 * (.5 + h) * sin(t * PI), 9 * (1 - t * .7), "#c77df5" if i % 3 else "#f0d4ff", "#6b349c")
			"warpOut", "warpIn":
				var into := o.kind == "warpIn"
				var w := (38 if into else 26) * pow(1 - t, 1.5)
				pen.alpha = .85 * (1 - t)
				pen.rect(x - w, y - 150, w * 2, 172, "#ffcf6a")
				pen.rect(x - w * .5, y - 150, w, 172, "#fffbe6")
				pen.alpha = 1 - t
				if into:
					pen.ring(x, y + 6, 30 + 64 * out, "#ffcf6a", 9 * (1 - t) + 1)
					pen.ring(x, y + 6, 18 + 44 * out, "#e5566a", 5 * (1 - t) + 1)
				pen.alpha = 1
				for i in 12:
					var h := spot(o.seed + i * 1.9)
					var a := i * TAU / 12
					var d := (24 + 52 * h) * out if into else (44 + 20 * h) * (1 - out)
					block(x + cos(a) * d, y + sin(a) * d * .6 - (30 * sin(t * PI) * h if into else 110 * out * h), 8 * (1 - t * .8), "#ffe08a" if i % 2 else "#e5566a", "#7c2c3c")
			"dust":
				for i in 4:
					var h := spot(o.seed + i * 2.1)
					var a := h * TAU
					pen.alpha = .8 * (1 - t)
					block(x + cos(a) * (5 + 12 * out), y + 8 + sin(a) * 5 - 12 * out * h, (9 + 4 * h) * (1 - t * .6), "#e6d3ad", "#a98d68")
			"cut":
				# One clean stroke through the body along the dash.
				var l := (46 + 6 * mini(o.n, 6)) * (1.45 if o.dead else 1.0)
				var w := (10 if o.dead else 7) * pow(1 - t, 1.4)
				var off := 14 + 26 * out
				pen.translate(x, y)
				pen.rotate(o.a)
				for layer in [[1.55, "#e2572e" if o.dead else "#b8652a"], [1.15, "#ffd262"], [.6, "#fffdf2"]]:
					pen.poly([off - l, 0, off, -w * layer[0], off + l * .8, 0, off, w * layer[0]], layer[1])
				if o.dead:
					for d in [-1, 1]:
						pen.save()
						pen.rotate(d * .85)
						pen.poly([-l * .55, 0, 0, -w * .5, l * .55, 0, 0, w * .5], "#fff2c0")
						pen.restore()
			"heart":
				# The lost heart jumps up and splits.
				var hop := 34 * sin(minf(1, t * 1.5) * PI * .5)
				var split := clampf((t - .2) / .8, 0, 1)
				var s := 21 * (1 + .35 * maxf(0, 1 - t * 6))
				pen.alpha = (.35 if drag else 1.0) * minf(1, (1 - t) * 3)
				for d in [-1, 1]:
					pen.save()
					pen.translate(x + d * 15 * split, y - hop + 46 * split * split)
					pen.rotate(d * .85 * split)
					put("half%d" % d, 0, 0, s)
					pen.restore()
		pen.restore()


## A beaten enemy is thrown along the hit before it bursts.
func corpse_art() -> void:
	for o in corpses:
		var t := o.age / o.life
		o.e.blink = .13 if t < .3 else 0.0
		pen.save()
		pen.alpha = .3 if drag else 1.0
		pen.translate(o.e.x, o.e.y - 26 * sin(t * PI))
		# A toy tips over by itself, so it hardly spins.
		o.e.fallen = t
		pen.rotate(o.spin * t * (.2 if MOBS.has(foe_sprite(o.e)) else 1.0))
		pen.scale(1 - .35 * t * t, 1 - .35 * t * t)
		pen.translate(-o.e.x, -o.e.y)
		draw_foe(o.e, p.x < o.e.x)
		pen.restore()


func vignette(k: float) -> void:
	if k <= .01:
		return
	if not red_edge:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0, .44, .7, 1])
		ramp.colors = PackedColorArray([Color.html("#e0202000"), Color.html("#e0202000"), Color.html("#dc1f2488"), Color.html("#a80a16f2")])
		var disc := GradientTexture2D.new()
		disc.gradient = ramp
		disc.fill = GradientTexture2D.FILL_RADIAL
		disc.fill_from = Vector2(.5, .5)
		disc.fill_to = Vector2(.5 + 74 / 105.0, .5)
		disc.width = 105
		disc.height = 182
		red_edge = disc
	pen.picture(red_edge, 0, 92, W, H - 92, Color(1, 1, 1, minf(1, k)))


# Defeat: freeze on the cause, fall, settle.

func death_art() -> void:
	var x: float = demise.x
	var y: float = demise.y
	var src: Pt = demise.src
	var why: String = demise.why
	var t: float = ui_time - demise.t
	var body := Pt.new(x, y)
	var cause := src if src else body
	var foe: Foe = null
	var pool := false
	if src:
		for e in foes:
			if e.h > 0 and span(e, src) < e.r + 8:
				foe = e
				break
		pool = not foe and pools.any(func(o: Pool) -> bool: return span(o, src) < 10)
	var r := foe.r * 1.5 + 6 if foe else 58.0 if pool else 34.0
	var ease := 1 - (1 - clampf(t / .22, 0, 1)) ** 3
	var fall := clampf((t - DEATH_HOLD) / (DEATH_LAND - DEATH_HOLD), 0, 1)
	var settled := clampf((t - DEATH_LAND) / .4, 0, 1)
	pen.save()
	# The field goes dark except for the thing that hit.
	for layer in [[16.0, .36], [5.0, .46 + .2 * settled]]:
		pen.alpha = layer[1] * ease
		pen.outside(cause.x, cause.y, r + layer[0], "#07131a")
	pen.alpha = 1
	if foe:
		var s := 1.12 + .34 * (1 - ease)
		pen.save()
		pen.translate(foe.x, foe.y)
		pen.scale(s, s)
		pen.translate(-foe.x, -foe.y)
		draw_foe(foe, p.x < foe.x)
		pen.restore()
	var close := r + 3 + 34 * (1 - ease)
	pen.ring(cause.x, cause.y, close, "#3d1216", 7)
	pen.ring(cause.x, cause.y, close, RED, 3)
	# Steps from the attacker to the player.
	var gap := span(cause, body)
	if gap > r + 40:
		var n := int((gap - r - 34) / 13)
		var shown := ceili(n * clampf((t - .1) / .2, 0, 1))
		pen.alpha = 1 - fall
		for i in shown:
			var d := r + 14 + i * 13
			var u := js_round(cause.x + (x - cause.x) / gap * d)
			var v := js_round(cause.y + (y - cause.y) / gap * d)
			pen.rect(u - 4, v - 4, 8, 10, "#3d1216")
			pen.rect(u - 3, v - 3, 6, 6, RED)
		pen.alpha = 1
	# The player is thrown away from the hit and lands flat.
	var away := -1 if cause.x > x else 1
	var size := hero_size()
	var to := clampf(x + away * 36, 52, W - 52)
	var hop := 30 * sin(fall * PI) if fall < 1 else 7 * sin(clampf((t - DEATH_LAND) / .16, 0, 1) * PI)
	var hx := x + (to - x) * (1 - (1 - fall) ** 2)
	var hy := y - 7 + 15 * fall - hop
	var tremble := 3 * sin(t * 95) * (1 - t / .26) if t < .26 else 0.0
	pen.save()
	footing(hx, y + 4 * fall, 22)
	if t > DEATH_LAND and t < DEATH_LAND + .4:
		pen.part(effect_sheets[0], Rect2(mini(7, int((t - DEATH_LAND) * 20)) * 128, 0, 128, 128), hx - 44, y - 34, 88, 88)
	pen.translate(hx + tremble, hy)
	# The toy falls over by itself. A short squash marks the landing.
	var press := .16 * maxf(0, 1 - (t - DEATH_LAND) / .14) if t > DEATH_LAND else 0.0
	pen.scale(1 + press, 1 - press)
	if cause.x < x:
		pen.scale(-1, 1)
	hero_art(0, 0, size)
	if t < .1:
		shade_hero("#fff7e6", .92, size)
	elif t < DEATH_HOLD:
		shade_hero("#e8423c", .42, size)
	elif settled:
		shade_hero("#16242c", .34 * settled, size)
	pen.restore()
	if settled:
		for i in 3:
			var a := t * 4.4 + i * TAU / 3
			star(hx + away * 25 + 15 * cos(a), y - 17 + 5 * sin(a), 5 * settled, a * .5, GOLD, "#6b3a24")
	# Cause beside the thing that did it. The revive window repeats it in its own text.
	var show := clampf((t - .12) / .12, 0, 1)
	if why and show and mode != "revive":
		var w := pen.measure(why, 21) + 30
		var above := cause.y - r - 31 > 118 and not (src and y < cause.y and absf(x - cause.x) < w / 2 + 30 and gap < r + 90)
		pen.alpha = show
		pen.translate(clampf(cause.x, w / 2 + 12, W - w / 2 - 12), cause.y + (-1 if above else 1) * (r + 27) + (1 if above else -1) * 8 * (1 - show))
		pen.box(-w / 2, -19, w, 38, 10, "#4a171bf5")
		pen.text(why, 0, 1, 21, WHITE)
	pen.restore()


# Dash trail, kill pops and landing. Kept below live targets, warnings and pickups.

## Outer colour and core colour of one piece of a trail look. The plain look follows the augments and the combo.
func trail_ink(style: int, j: int, col: String) -> Array:
	match style:
		1: return ["#7df0c2", WHITE]
		2: return ["#ffb3d9" if posmod(j, 6) < 3 else "#a9dcff", WHITE]
		3: return ["#ff7a3c", "#ffe08a"]
		4: return ["#ffd15c", CREAM]
		5: return [Color.from_hsv(fposmod(j * .05 - ui_time * .6, 1), .5, 1), WHITE]
		6: return ["#8fdcf5" if posmod(j, 8) < 4 else "#b9e8ff", WHITE]
		7: return ["#8a5236", "#ffe3b8"]
		8: return ["#ff8fb1", "#fff0f5"]
		9: return ["#5fbf5a" if posmod(j, 10) < 5 else "#7fd36a", "#e9ffd8"]
	return [col, CREAM]


## One piece of trail along +x, d long and w thick on each side.
func trail_piece(style: int, index: int, d: float, w: float, t: float, col: String) -> void:
	var ink := trail_ink(style, index, col)
	pen.rect(-.5, -w, d + 1, w * 2, ink[0])
	pen.rect(-.5, -w * .37, d + 1, w * .74, ink[1])
	for side in [-1, 1]:
		pen.rect(0, side * w, d + .5, 2, "#94432e" if side == 1 else WHITE)
		if index % 4 == 0:
			var y: float = side * (w + 7 + 14 * (1 - t))
			if style == 4:
				star(-4, y, 5 + 2 * t, index, GOLD, "#7a4a1c")
			elif style == 6:
				pen.ring(-4, y, 3 + 3 * t, "#e9fbff", 1.5)
			elif style == 8:
				pen.text("♥", -4, y, 9 + 4 * t, "#ff5c8a")
			elif style == 9:
				var turn: float = side * .6
				pen.save()
				pen.translate(-4, y)
				pen.rotate(turn)
				pen.poly([-6, 0, -2, -3.5, 5, 0, -2, 3.5], "#4aa84a")
				pen.restore()
			elif style == 7:
				var bit: String = ["#ff7a9a", "#7fd9ff", "#ffe066", "#9ee87a"][posmod(index >> 2, 4)]
				pen.poly([-7, y - 1.5, 3, y - 1.5, 3, y + 1.5, -7, y + 1.5], bit)
			else:
				pen.poly([-14, y, 0, y - 3 * t, 7, y, 0, y + 3 * t], GOLD)


func rush_art(col: String) -> void:
	if drag:
		return
	for j in trail.size():
		var a := trail[j]
		var b: Pt = trail[j + 1] if j + 1 < trail.size() else p
		var t := a.t / .24
		var d := span(a, b)
		if not d:
			continue
		var w := (11 + mini(5, burst) * 1.7) * sqrt(maxf(0, t)) * minf(1, (a.index + 1) / 5.0)
		pen.save()
		pen.translate(a.x, a.y)
		pen.rotate(atan2(b.y - a.y, b.x - a.x))
		pen.alpha = t * .84
		trail_piece(trail_style, a.index, d, w, t, col)
		pen.restore()
	if dash and trail.size() > 3:
		for echo in [[8, .13], [4, .29]]:
			if trail.size() >= echo[0]:
				var q := trail[-echo[0]]
				pen.save()
				pen.alpha = echo[1]
				hero_art(q.x, q.y - 7, hero_size() - 6, p.x < q.x)
				pen.restore()
	if not dash and land.size():
		_landing()
	for o in pops:
		var f := 1 - o.life / .44
		var u := 1 - (1 - f) ** 3
		pen.save()
		pen.translate(o.x, o.y)
		pen.rotate(o.angle)
		pen.alpha = minf(1, (1 - f) * 1.7)
		for j in 6:
			var a := j * TAU / 6 + o.n * .58
			var d := 12 + (j % 3 * 10 + 19) * u
			var w := (8 if j % 2 else 6) * (1 - f * .7)
			pen.save()
			pen.translate(cos(a) * d, sin(a) * d)
			pen.rotate(a + f * 3)
			tile(-w / 2, -w / 2, w, w, 2, o.col if j % 2 else CREAM, "#934b3c" if j % 2 else "#c77a35")
			pen.restore()
		pen.restore()
		if not o.badge:
			continue
		pen.save()
		pen.translate(o.badge.x, o.badge.y - 9 * u)
		var s := 1 + .15 * sin(f * PI * 4) * (1 - f)
		pen.scale(s, s)
		pen.alpha = minf(1, (1 - f) * 2.7)
		pen.ring(0, 2, 15, "#502836")
		pen.ring(0, 0, 14, "#b73452" if o.n >= 5 else "#903f22")
		pen.ring(0, 0, 14, o.col, 2)
		pen.text(str(o.n), 0, 0, 11 if o.n > 99 else 16, WHITE)
		if o.n == 3 or o.n % 5 == 0:
			star(11, -11, 7, .3, GOLD, "#904626")
		pen.restore()


func _landing() -> void:
	var u: float = (time - land.t) / .29
	if u > 1:
		land = {}
		return
	var at := Vector2(land.x, land.y)
	pen.save()
	pen.alpha = (1 - u) * .74
	var r := 27 + 30 * sqrt(maxf(0, u))
	if land.count >= 2:
		for j in 8:
			pen.save()
			pen.translate(at.x, at.y)
			pen.rotate(j * PI / 4)
			pen.scale(1, maxf(.01, 1 - u))
			pen.poly([r - 6, 0, r + 3, -5, r + 13, 0, r + 3, 5], "#ff91a0" if land.count >= 5 else "#ffbd50")
			diamond(r + 3, 0, 2, WHITE)
			pen.restore()
	pen.ring(at.x, at.y, r, CREAM, 2 * (1 - u) + .2)
	for j in 6:
		glint(at.x + r * cos(j * PI / 3), at.y + r * sin(j * PI / 3), 7 * (1 - u), GOLD)
	pen.restore()
