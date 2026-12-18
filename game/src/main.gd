extends "res://src/screens.gd"
## Entry point: the frame loop, touch input and the picture of the fight.

## Where the 420 x 820 screen sits in the window.
var origin := Vector2.ZERO
var _backdrop: Texture2D
var toon_panel: Window


func _ready() -> void:
	pen = Pen.new(get_canvas_item())
	# Adding ?ui=toy to the page address tries the rendered toy UI. Nothing is sent anywhere.
	if OS.has_feature("web"):
		var query: Variant = JavaScriptBridge.eval("window.location.search", true)
		if query is String and (query as String).contains("ui=toy"):
			ui_skin = "toy"
	load_art()
	load_save()
	feats_check(true)
	setup_sound()
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.html("#30493e"), Color.html("#101c19")])
	var disc := GradientTexture2D.new()
	disc.gradient = ramp
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(.5, .5)
	disc.fill_to = Vector2(1.2, .5)
	_backdrop = disc
	get_viewport().size_changed.connect(_place)
	_place()
	start()
	mode = "home"
	if OS.is_debug_build() and OS.has_feature("pc"):
		_debug_panel()


## The sliders for the cartoon light get a real window next to the game.
func _debug_panel() -> void:
	get_viewport().gui_embed_subwindows = false
	toon_panel = preload("res://src/toon_panel.gd").new(self)
	add_child(toon_panel)
	if OS.get_cmdline_user_args().has("toon"):
		toon_panel.open.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	if toon_panel and event.pressed and not event.is_echo() and event.keycode == KEY_F1:
		toon_panel.open()


func _exit_tree() -> void:
	WorkerThreadPool.wait_for_task_completion(_warming)
	pen.free_items()


func _place() -> void:
	var view := get_viewport_rect().size
	var screen := Vector2(DisplayServer.window_get_size())
	pen.sharp = maxf(1, screen.x / view.x)
	origin = ((view - Vector2(W, H)) / 2).round()
	if OS.has_feature("mobile"):
		# Keep the score bar clear of a camera hole.
		origin.y = clampf(DisplayServer.get_display_safe_area().position.y / pen.sharp, origin.y, maxf(origin.y, view.y - H))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if pen:
				_leave()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()


## Another app came to the front.
func _leave() -> void:
	pause()


## The Android back button.
func _go_back() -> void:
	if name_box:
		name_box.queue_free()
		name_box = null
		return
	match mode:
		"play", "rest": pause()
		"pause": _resume()
		"shop": _cancel_buy() if buying >= 0 else close_shop()
		"board": close_board()
		"ready", "lost", "daily", "feats", "missions": go_home()
		"home": get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if name_box:
		if event.is_action_pressed("ui_cancel"):
			_go_back()
		return
	if event is InputEventScreenTouch:
		var at := Pt.new(event.position.x - origin.x, event.position.y - origin.y)
		if event.canceled:
			touch_cancel(event.index)
		elif event.pressed:
			touch_down(event.index, at)
		else:
			touch_up(event.index, at)
	elif event is InputEventScreenDrag:
		touch_move(event.index, Pt.new(event.position.x - origin.x, event.position.y - origin.y))


func _process(delta: float) -> void:
	frame(minf(.06, delta))


func frame(dt: float) -> void:
	ui_time += dt
	step_sound(dt)
	if finale.size() and mode != "pause":
		finale.t += dt
		if finale.t >= FINALE_TIME:
			finale = {}
	if drag or mode == "pick" or mode == "pause":
		dt = 0
	clock += dt
	step_bumps(dt)
	if mode == "dying":
		shake = maxf(0, shake - dt * 12)
		flash = maxf(0, flash - dt)
		if ui_time - demise.t >= DEATH_TIME:
			end_death()
	if not drag and mode == "rest":
		rest = maxf(.01, rest - dt)
		if rest <= .01 and not dash and morph.is_empty():
			rest = 0
			next_wave()
	while dt > 0:
		var q := minf(1 / 120.0, dt)
		update(q)
		dt -= q
	flush_tone()
	paint()


func paint() -> void:
	pen.begin(Vector2.ZERO)
	var view := get_viewport_rect().size
	if view.x > W + 1 or view.y > H + 1:
		pen.picture(_backdrop, 0, 0, view.x, view.y)
	pen.save()
	pen.translate(origin.x, origin.y)
	pen.clip(0, 0, W, H)
	var guide := path(pull(), p, true)
	buttons = []
	match mode:
		"home": home_ui()
		"ready": ready_ui()
		"daily": daily_ui()
		"feats": feats_ui()
		"missions": missions_ui()
		"shop": shop_ui()
		"board": board_ui()
		"pause", "lost": camp_menu()
		_: _fight(guide)
	touch_art()
	pen.restore()
	pen.finish()


# Aiming

## Show only the start of the dash. The player reads the rest from the angle.
func _glimpse(route: Array[Seg]) -> Array[Seg]:
	if first or route.is_empty():
		return route
	var total := 0.0
	for s in route:
		total += s.d
	# The guide springs out when the pull starts.
	var u := clampf((ui_time - drag.t) / .18, 0, 1) if drag else 1.0
	var left := clampf(total * .9, 160, 340) * (1 + 2.7 * (u - 1) ** 3 + 1.7 * (u - 1) ** 2)
	var out: Array[Seg] = []
	for s in route:
		if s.d <= left:
			out.append(s)
			left -= s.d
			if s.exit or left < 1:
				break
			continue
		var k := left / s.d
		var o := Seg.new()
		o.a = s.a
		o.b = Pt.new(s.a.x + (s.b.x - s.a.x) * k, s.a.y + (s.b.y - s.a.y) * k)
		o.d = left
		o.tail = true
		if left > .01:
			out.append(o)
		break
	return out


## The band a dash sweeps. Where it crosses itself the earlier pass wins, so overlaps never get brighter.
func _ribbon(route: Array[Seg], r: float, color: String) -> void:
	if route.is_empty():
		return
	var tone := Color.html(color)
	var shade := func(n: float) -> float: return maxf(.2, pow(.72, n)) * 72 / 255
	var taken: Array[PackedVector2Array] = []
	var n := 0
	for s in route:
		var a := Vector2(s.a.x, s.a.y)
		var b := Vector2(s.b.x, s.b.y)
		var way := (b - a) / s.d
		var side := way.orthogonal() * r
		var mid := .28 if n else .72
		var from: float = shade.call(maxf(0, n - .5))
		var middle: float = shade.call(n)
		var to: float = 0.0 if s.tail else shade.call(n + .5 if s.bounced else float(n))
		var caps := [PackedVector2Array(), PackedVector2Array()]
		for i in 9:
			caps[0].append(a + way.rotated(PI / 2 + PI * i / 8) * r)
			caps[1].append(b + way.rotated(-PI / 2 + PI * i / 8) * r)
		var m := a.lerp(b, mid)
		for band in [[caps[0], from, from, 0.0, 1.0], [PackedVector2Array([a + side, m + side, m - side, a - side]), from, middle, 0.0, mid],
			[PackedVector2Array([m + side, b + side, b - side, m - side]), middle, to, mid, 1.0], [caps[1], to, to, 0.0, 1.0]]:
			var pieces: Array[PackedVector2Array] = [band[0]]
			for old in taken:
				var rest: Array[PackedVector2Array] = []
				for piece in pieces:
					rest.append_array(Geometry2D.clip_polygons(piece, old))
				pieces = rest
			for piece in pieces:
				var colors := PackedColorArray()
				for q in piece:
					var t := clampf(((q - a).dot(way) / s.d - band[3]) / (band[4] - band[3]), 0, 1)
					colors.append(Color(tone, lerpf(band[1], band[2], t) * pen.alpha))
				pen.shaded(piece, colors)
		taken.append(pen.capsule(a, b, r))
		if s.bounced:
			n += 1
	pen.save()
	n = 0
	for i in route.size():
		var s := route[i]
		pen.alpha = maxf(.52, pow(.72, n * .65))
		_arrow_lane(s.a, s.b, r, color, false, route[i - 1] if i else null, true)
		pen.alpha = 1
		if s.bounced and s.next:
			n += 1
			var nx := (s.b.x - s.a.x) / s.d - s.next.x
			var ny := (s.b.y - s.a.y) / s.d - s.next.y
			var k := hypot(nx, ny)
			k = 12 / k if k else 12.0
			pen.line(s.b.x - nx * k, s.b.y - ny * k, s.b.x + nx * k, s.b.y + ny * k, color, 3)
	pen.restore()


func _arrow_lane(a: Pt, b: Pt, r: float, color: String, stop := false, previous: Seg = null, arrows_only := false) -> void:
	var d := span(a, b)
	if not d:
		return
	pen.save()
	pen.translate(a.x, a.y)
	pen.rotate(atan2(b.y - a.y, b.x - a.x))
	if not arrows_only:
		pen.rect(0, -r, d, 2 * r, color + "40")
	var h := minf(12, r)
	var n := (1 if d < 230 else 2) if arrows_only else maxi(1, roundi(d / 74))
	if d >= 38:
		for j in n:
			var x := (j + .5) * d / n + 4
			# Keep the outgoing arrow readable when a rebound retraces it.
			if previous and previous.b == a and x < previous.d + 10:
				var k := minf(x / previous.d, 1)
				if hypot((b.x - a.x) * x / d + (a.x - previous.a.x) * k, (b.y - a.y) * x / d + (a.y - previous.a.y) * k) < 26:
					continue
			pen.poly([x - 9, -h, x, 0, x - 9, h, x - 5, 0], color)
	if stop:
		pen.line(d, -r, d, r, color, 3)
	pen.restore()


func _shot_lane(e: Foe, a: float, d: float) -> void:
	_arrow_lane(Pt.new(e.x + 38 * cos(a), e.y + 38 * sin(a)), Pt.new(e.x + d * cos(a), e.y + d * sin(a)), 9, "#ff987c")


func _sling() -> void:
	var dx := drag.b.x - drag.a.x
	var dy := drag.b.y - drag.a.y
	var d := hypot(dx, dy)
	if d < 10:
		return
	var r := dash_radius()
	var draw := minf(1, d / 100)
	var tail := r + 11 + draw * 45
	pen.save()
	pen.translate(p.x, p.y)
	pen.rotate(atan2(dy, dx))
	var band := PackedVector2Array([Vector2(r * .52, -r * .85)])
	for i in 9:
		var t := i / 8.0
		var from := Vector2(tail - 6, -8)
		var mid := Vector2(tail + 5, 0)
		var to := Vector2(tail - 6, 8)
		band.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
	band.append(Vector2(r * .52, r * .85))
	for layer in [[DARK, 6.0], ["#ffdf96", 3.0]]:
		pen.stroke(band, layer[0], layer[1])
	if draw >= 1:
		pen.glow(tail - 2, 0, 18 + 2 * sin(ui_time * 20), "#ffd35b99")
	pen.ring(tail - 2, 0, 7, DARK)
	pen.ring(tail - 2, 0, 4, GOLD)
	pen.restore()


## The hero stretches toward the pull and trembles at full power.
func _lean() -> Array:
	var dx := drag.b.x - drag.a.x
	var dy := drag.b.y - drag.a.y
	var d := hypot(dx, dy)
	if d < 10:
		return squash()
	var draw := minf(1, d / 100)
	var k := .018 * sin(ui_time * 55) if draw >= 1 else 0.0
	return [atan2(dy, dx), 1 + .13 * draw + k, 1 - .09 * draw - k]


func _reticle(x: float, y: float, color: String) -> void:
	pen.save()
	pen.translate(x, y)
	pen.ring(0, 0, 23, "#071f2b60")
	for i in 4:
		pen.rotate(PI / 2)
		pen.arc(0, 0, 22, .28, PI / 2 - .28, DARK, 7)
		pen.arc(0, 0, 22, .28, PI / 2 - .28, color, 4)
		pen.poly([-7, -21, 0, -33, 7, -21, 0, -16], DARK)
		pen.poly([-5, -22, 0, -30, 5, -22, 0, -18], color)
	pen.restore()


# Around the hero

func _dash_ring() -> void:
	# The same bars, lying on the ground round the feet. Only the near side shows, left to right.
	var n := slots()
	var span := 3.9
	var r := dash_radius() + 2
	var gap := 9 / r
	var step := (span + gap) / n
	for i in n:
		var from := PI / 2 + span / 2 - i * step
		var bar := func(fill: float, color: String, w: float) -> void:
			var points := PackedVector2Array()
			for j in 13:
				var a := from - (step - gap) * fill * j / 12
				points.append(Vector2(p.x + cos(a) * r, p.y + 14 + sin(a) * r * DEPTH))
			pen.stroke(points, color, w)
		bar.call(1, DARK, 11)
		bar.call(1, "#385258", 6)
		if i < charges:
			bar.call(1, "#48e8bc", 7)
			bar.call(1, "#baffeb", 3)
			if i == charges - 1 and charge_pulse > 0:
				pen.save()
				pen.alpha *= charge_pulse / .16
				bar.call(1, WHITE, 7)
				pen.restore()
		elif i == charges and refill > 0:
			bar.call(minf(1, refill / delay()), "#78acaa", 6)


func _blade_fan(col: String) -> void:
	if not dash and phase <= 0:
		return
	var a := -PI / 2
	if dash and dash.path.size():
		var s := dash.path[0]
		a = atan2(s.b.y - s.a.y, s.b.x - s.a.x)
	pen.save()
	pen.translate(p.x, p.y)
	pen.rotate(a)
	for side in [-1, 1]:
		pen.save()
		pen.scale(1, side)
		if dash:
			pen.poly([39, 0, 18, 22, -18, 30, -48, 21, -10, 20, 11, 15], col)
			pen.poly([39, 0, 16, 18, -17, 26, -38, 23, -10, 22, 14, 15], WHITE)
			pen.poly([0, 17, -41, 14, -59, 8, -26, 10], GOLD)
		else:
			glint(0, 27, 6, CREAM)
		pen.restore()
	pen.restore()


func _hit_bar() -> void:
	if hp <= 0 or hp_time <= 0 and hp > 1:
		return
	var x := clampf(p.x, 49, 371)
	var y := p.y + (1 if p.y < 199 else -1) * (dash_radius() + 14)
	pen.save()
	pen.alpha = 1.0 if hp == 1 else minf(1, hp_time * 5)
	pen.box(x - 35, y - 8, 70, 16, 7, "#07141ef5")
	pen.text("♥", x - 26, y, 11, "#ff6376")
	for i in cap:
		pen.box(x - 17 + i * 10, y - 3.5, 8, 7, 1.6, "#ff6376" if i < hp else "#483642")
	pen.restore()


func _draw_hero(aim: Pt, col: String) -> void:
	pen.glow(p.x, p.y, 50, "#ffe39460")
	footing(p.x, p.y, 22, true)
	_blade_fan(col)
	if locked > 0 and hp_time <= 0:
		pen.text("충전 중", clampf(p.x, 40, 380), p.y + (1 if p.y < 190 else -1) * (dash_radius() + 15), 14, CREAM)
	var press := _lean() if drag else squash()
	pen.save()
	pen.alpha = .55 + .4 * cos(time * 28) if inv > 0 else 1.0
	pen.translate(p.x, p.y - 7)
	pen.rotate(press[0])
	pen.scale(press[1], press[2])
	pen.rotate(-press[0])
	var look := 210.0
	if dash and dash.path.size():
		look = dash.path[0].b.x
	elif aim:
		look = aim.x
	# Thrown back by the hit: tip away from it, then recover.
	if shove.size() and not drag:
		pen.rotate(clampf(shove.x / 520, -1, 1) * .5)
	if look < p.x:
		pen.scale(-1, 1)
	hero_art(0, 0, hero_size())
	if hero_flash > 0:
		pen.alpha = 1
		shade_hero("#fff7e6" if hero_flash > .09 else "#ff3b34", .95 if hero_flash > .09 else .6, hero_size())
	pen.restore()


# Enemies

func _threat(e: Foe, hit: bool) -> void:
	if hit:
		for d in [-1, 1]:
			var r := e.r
			pen.poly([e.x + d * (r + 10), e.y - 9, e.x + d * (r + 2), e.y, e.x + d * (r + 10), e.y + 9, e.x + d * (r + 7), e.y], GOLD)
	elif (e.t < .58 or e.aim or e.rush or e.rounds) and not first:
		var x := e.x + e.r * (1.5 if MOBS.has(foe_sprite(e)) else 1.1)
		var y := e.y - e.r * .83 - 2 * sin(time * 24)
		# The pop-in is held at its fullest frame while the threat lasts.
		vfx("alert", x, y + 10, 2.5 / VFX_FPS, 0, .9)


## Two red pulses at the edge of the screen as a boss flies into a rage. Time runs on as normal.
func rage_glow() -> float:
	var u := (ui_time - rage_at) / RAGE_GLOW
	if u < 0 or u >= 1:
		return 0.0
	return (1 - u) * (.55 + .45 * absf(sin(u * PI * 2)))


## A big crown in the elite's colour pops up over a newly arrived elite, then fades.
func _crown_pop(e: Foe, bar_y: float) -> void:
	var age := clock - e.born
	if age < 0 or age >= CROWN_POP:
		return
	var grow := minf(1, age / .18)
	pen.save()
	pen.alpha = clampf((CROWN_POP - age) / .3, 0, 1)
	pen.translate(e.x, bar_y - 20 - 12 * smooth(age / CROWN_POP))
	var k := 2.4 * (grow + .25 * sin(grow * PI))
	pen.scale(k, k)
	_crown(0, 0, e.rank)
	pen.restore()


## A small crown beside an elite's life bar: gold, blue for fast, purple for tough (CROWN_INK).

func _crown(x: float, y: float, rank := 0) -> void:
	vfx(["crown_gold", "crown_blue", "crown_purple"][rank], x, y + 4, 0, 0, .62)


func _life_bar(e: Foe, x: float, y: float, w: float) -> void:
	var hit := float(base_damage())
	var n := ceili(e.full / hit)
	var left := ceili(e.h / hit)
	if n > int(w / 4):
		pen.box(x, y, w, 10, 3, DARK)
		pen.box(x + 2, y + 2, (w - 4) * e.h / e.full, 6, 1, RED)
		return
	var step := (w - 2) / n
	pen.box(x, y, w, 10, 4, "#231c26")
	for j in n:
		var a := x + 2 + j * step
		pen.box(a, y + 2, step - 2, 6, 1, "#ff645e" if j < left else "#503944")
		if j < left:
			pen.box(a, y + 2, step - 2, 2, 1, "#ffaaa0")


func _marks(e: Foe) -> void:
	if e.type == 10:
		pen.ring(e.x, e.y, 126, "#b799ff14")
		pen.dash = 4
		pen.gap = 7
		pen.ring(e.x, e.y, 126, "#cfadff95", 1.5)
		pen.dash = 0
		for o in foes:
			if ward(o) == e:
				pen.line(e.x, e.y, o.x, o.y, "#e5c2ff99", 2)
	elif e.type == 12 and e.twin and e.twin.h > 0:
		pen.dash = 6
		pen.gap = 4
		pen.line(e.x, e.y, e.twin.x, e.twin.y, "#ffe398", 2)
		pen.dash = 0
	elif e.type == 11 and drag:
		pen.ring(e.x, e.y, 98, "#ffbd6477", 2)
	elif e.type == 13:
		pen.ring(e.x, e.y, 31, "#cde6a3", 2)


func _warnings(e: Foe) -> void:
	var k := e.type
	var q := e.aim
	var col: String = KINDS[k][1] if KINDS.has(k) else GOLD
	if shield(e):
		weak_spot(e.x - (e.r + 15) * cos(e.angle), e.y - (e.r + 15) * sin(e.angle))
		# Chevrons run ahead of the shield towards the side it will cover next.
		if e.guard and e.turning:
			var gap := atan2(sin(e.turn - e.angle), cos(e.turn - e.angle))
			for j in 3:
				if absf(gap) < .25 + j * .3:
					break
				pen.save()
				pen.translate(e.x, e.y)
				pen.rotate(e.angle + signf(gap) * (.95 + j * .3))
				pen.translate(62, 0)
				pen.scale(1, signf(gap))
				pen.alpha = .9 - .25 * j
				pen.poly([-6, -5, 0, 4, 6, -5, 0, -1], col)
				pen.restore()
	if MELEE[k]:
		if not e.swing:
			return
		var far: float = MELEE[k]
		pen.sector(e.x, e.y, far, e.angle - PI / 3, e.angle + PI / 3, "#ff603638")
		var edge := PackedVector2Array([Vector2(e.x, e.y)])
		for i in 13:
			edge.append(Vector2(e.x, e.y) + Vector2.from_angle(e.angle - PI / 3 + PI * 2 / 3 * i / 12) * far)
		pen.stroke(edge, RED, 2, true)
		pen.sector(e.x, e.y, far * windup(e), e.angle - PI / 3, e.angle + PI / 3, "#ff4a2e66")
		if k == 3:
			pen.ring(e.x, e.y, QUAKE_REACH, "#ffb45a90", 2)
		return
	if e.guard or not q and not e.rounds and not e.rush:
		return
	if k == 7 or k == 8 or k == 4 and e.bomb:
		if not q:
			return
		var r := 58.0 if k == 8 else 82.0
		for o: Pt in [q, e.echo] if e.echo else [q]:
			pen.ring(o.x, o.y, r, col + "30")
			pen.ring(o.x, o.y, r, "#36192780", 4)
			pen.ring(o.x, o.y, r, col, 2)
			pen.ring(o.x, o.y, maxf(1, r * e.t / .9), col, 1.5)
			pen.line(o.x - 7, o.y, o.x + 7, o.y, col, 2)
			pen.line(o.x, o.y - 7, o.x, o.y + 7, col, 2)
		_arrow_lane(e, q, 8, "#ff987c")
	elif k == 5:
		_arrow_lane(e, q if q else Pt.new(e.x + e.rush.dx * e.rush.left, e.y + e.rush.dy * e.rush.left), e.r + 13, "#ff9078", true)
	else:
		var n := 2 if k == 4 else 1 if e.mini else 0
		for j in range(-n, n + 1):
			_shot_lane(e, e.angle + j * .27, 210)


func _draw_enemy(e: Foe, route: Array[Seg]) -> void:
	if e.volley:
		pen.ring(e.volley.x, e.volley.y, 14 + e.volley.t * 90, RED, 3)
	if e.slam:
		_slam_mark(e.slam)
	var hit := false
	var deflect := false
	for s in route:
		if s.foe == e:
			hit = hit or s.kind == "enemy"
			deflect = deflect or s.kind == "shield"
	if hit:
		pen.glow(e.x, e.y, e.r * 2.2, "#ffdc7aaa")
	# Who is an enemy shows on the ground, not on the toy.
	pen.oval(e.x, e.y + e.r * .84, e.r * 1.3, e.r * .62, "#e8433a")
	pen.oval(e.x, e.y + e.r * .84, e.r * 1.3 - 3, e.r * .62 - 2.4, "#7a2233b0")
	var recoil := maxf(0, e.blink / .13)
	pen.save()
	if recoil:
		pen.translate(e.x, e.y)
		pen.scale(1 + .22 * recoil, 1 - .19 * recoil)
		pen.translate(-e.x + (e.kick.x if e.kick else 0.0) * 10 * recoil, -e.y + (e.kick.y if e.kick else 0.0) * 10 * recoil)
	if e.stride and e.dazed <= 0 and not e.aim and not e.rush and not e.rounds and e.t > (.9 if e.type >= 5 else .58):
		pen.translate(0, -1.8 * absf(sin(9 * e.stride)))
	cast_art(e)
	var o := pose(e)
	var foot := e.y + e.r * .8
	pen.alpha = o.a
	pen.translate(e.x + o.x, foot + o.y)
	pen.scale(maxf(.02, o.sx), maxf(.02, o.sy))
	pen.translate(-e.x, -foot)
	if shield(e):
		shield_art(e, false)
	elif e.guard and e.dazed > 0:
		_dropped_shield(e)
	draw_foe(e, p.x < e.x)
	if shield(e):
		shield_art(e, true)
	pen.restore()
	if e.guard and e.dazed > 0:
		_dizzy(e)
	cast_glint(e)
	_threat(e, hit)
	if e.full > 1 and (e.type != 4 or drag):
		var w := 102.0 if e.type == 4 else 68.0 if e.mini else 44.0
		# A tall boss carries its bar over its crown.
		var top := e.y - e.r * (2.75 if TALL.has(MOBS.get(foe_sprite(e), "")) else 1.6 if MOBS.has(foe_sprite(e)) else 1.0) - 18
		var bar_x := clampf(e.x - w / 2, 16, W - w - 16)
		var bar_y := e.y + e.r + 9 if top < 96 else top
		_life_bar(e, bar_x, bar_y, w)
		if e.elite:
			_crown(bar_x - 9, bar_y + 4, e.rank)
			_crown_pop(e, bar_y)
	if e.shell:
		# The toy shell is made for a reach of 20.
		vfx("shell", e.x, e.y, time, 0, (e.r + 12) / 20.0)
	if ward(e):
		pen.ring(e.x, e.y, e.r + 4, "#e5baff", 2)
	if e.type == 12 and drag and hit and e.twin and not route.any(func(s: Seg) -> bool: return s.foe == e.twin and s.kind == "enemy"):
		pen.text("함께", e.x, e.y - 45, 13, GOLD)
	if deflect:
		pen.text("반사", e.x, e.y - e.r - ((62 if e.guard else 42) if sin(e.angle) < -.3 else 23), 14, GOLD)
	if hit:
		var h := e.y - e.r - (26 if e.full > 1 else 14)
		pen.poly([e.x - 7, h - 6, e.x + 7, h - 6, e.x, h + 5], "#533329")
		pen.poly([e.x - 5, h - 5, e.x + 5, h - 5, e.x, h + 3], GOLD)


## The ring closes on the spot the king will slam. A filled disc grows inside it.
func _slam_mark(q: Timed) -> void:
	var k := clampf(1 - q.t / SLAM_TIME, 0, 1)
	pen.ring(q.x, q.y, SLAM_R, "#ff9a3c30")
	pen.ring(q.x, q.y, SLAM_R, "#36192780", 4)
	pen.ring(q.x, q.y, SLAM_R, "#ffb347", 2.5)
	pen.ring(q.x, q.y, maxf(1, SLAM_R * k), "#ffb34755")
	pen.ring(q.x, q.y, maxf(1, SLAM_R * k), "#ffd27a", 1.5)
	pen.text("!", q.x, q.y - 2, 24, GOLD)


## While dizzy the king's shield lies on the ground beside him.
func _dropped_shield(e: Foe) -> void:
	var keep_alpha := pen.alpha
	pen.alpha = keep_alpha * .55
	var side := posmod(roundi(e.angle / TAU * SHIELD_TURNS), SHIELD_TURNS)
	mob("king_shield", side, e.x + 52 * cos(e.angle), e.y + 52 * sin(e.angle) * .72 + 22, e.r)
	pen.alpha = keep_alpha


func _dizzy(e: Foe) -> void:
	var top := e.y - e.r * 1.9 - 6
	vfx("dizzy", e.x, top + 8, time, 0, 1.1)
	pen.box(e.x - 28, top - 33, 56, 24, 11, "#0a1828e0")
	pen.text("빈틈!", e.x, top - 21, 15, GOLD)


# Things on the ground and in the air

func _draw_gems() -> void:
	for g in gems:
		var t := clampf((time - g.at) / g.span, 0, 1)
		var u := (1 - t) ** 2
		var x := g.x + (g.ox - g.x) * u
		var y := g.y + (g.oy - g.y) * u
		pen.ring(x, y + 5, 4, "#13312170")
		shard(g, x, y - 4 * t * (1 - t) * g.lift, 1 - .42 * u)
	for o in pulls:
		var t := clampf((time - o.start) / o.span, 0, 1)
		shard(o.g, o.g.x + (p.x - o.g.x) * t * t, o.g.y + (p.y - o.g.y) * t * t - 14 * sin(t * PI), 1 - .78 * t * t)


func _targeted(o: Item, route: Array[Seg]) -> bool:
	return route.any(func(s: Seg) -> bool: return near(o, s.a, s.b, s.d) <= width() + 16)


func _draw_items(route: Array[Seg]) -> void:
	for o in items:
		var t := clampf((time - o.at) / .3, 0, 1)
		var u := (1 - t) ** 2
		var x := o.x + (o.ox - o.x) * u
		var y := o.y + (o.oy - o.y) * u
		var h := 4 * t * (1 - t) * 22 + (0.0 if t < 1 else 1.6 + 1.6 * sin(time * 3.2 + o.x))
		pen.glow(x, y, 26, "#ff647e66" if o.value else "#73caff66")
		pen.ring(x, y + 12, 8, "#13213170")
		if usable(o) and _targeted(o, route):
			pen.ring(x, y - 1, 21, WHITE, 2)
		# A boss leaves a pair of hearts, worth two.
		if o.value == 2:
			put("heart", x + 8, y - 5 - h, 14)
			put("heart", x - 4, y + 1 - h, 18)
		else:
			put("heart" if o.value else "magnet", x, y - h, 18)


func _item_preview(route: Array[Seg]) -> void:
	for o in items:
		if _targeted(o, route):
			var t := ("체력 가득" if hp == cap else "체력 +%d" % mini(o.value, cap - hp)) if o.value else "경험치 모두 흡수" if gems.size() else "수집할 경험치 없음"
			pen.text(t, 210, 792 if combo.size() and combo.n >= 2 else 754, 16, "#ff96ab" if o.value else "#73caff")
			return


func _draw_quakes() -> void:
	for q in quakes:
		var k := q.t / QUAKE_REACH
		pen.save()
		pen.alpha = 1 - k * .6
		pen.ring(q.x, q.y, q.t, "#ffb45a", 6 - 3 * k)
		pen.ring(q.x, q.y, q.t - 7, "#fff0c8", 2)
		pen.restore()


func _draw_pools() -> void:
	for z in pools:
		pen.save()
		pen.alpha = minf(1, z.t * 3)
		vfx("puddle", z.x, z.y, time)
		if z.tick > 0:
			pen.ring(z.x, z.y, 54, WHITE, 3, z.tick / .6)
		pen.restore()


func _draw_shots() -> void:
	for o in shots:
		if o.own:
			pen.glow(o.x, o.y, 26, "#70aeffee" if o.magic else "#ffdb78ee")
			pen.line(o.x, o.y, o.x - o.vx * .04, o.y - o.vy * .04, "#85b7ff" if o.magic else GOLD, 6)
			pen.ring(o.x, o.y, 6, WHITE)
			continue
		vfx(_shot_look(o), o.x, o.y + 6, time, atan2(o.vy, o.vx), 1.15)


## Cards from the card soldiers and the card king, rubber balls from the jack-in-the-box, blocks from the toy box.
func _shot_look(o: Shot) -> String:
	if not o.owner:
		return "shot_ball"
	if o.owner.type == 4:
		return "shot_block"
	if o.owner.type == 2 or o.owner.mini:
		return "shot_card"
	return "shot_ball"


func _draw_fx() -> void:
	pen.save()
	for o in fx:
		pen.alpha = maxf(0, o.t / .4) * (.12 if drag else 1.0)
		match o.kind:
			# 0 a landing, 1 a hit that did not kill, 2 a beaten enemy going up in smoke.
			"sheet":
				pen.alpha = .12 if drag else 1.0
				match o.sheet:
					0: vfx("land", o.x, o.y, .4 - o.t, 0, o.size / 80.0)
					1: vfx("hit_enemy", o.x, o.y, .4 - o.t, -PI / 2, o.size / 90.0)
					_: vfx("poof_boss" if o.size > 120 else "poof", o.x, o.y + o.size * .2, .4 - o.t, 0, o.size / (150.0 if o.size > 120 else 90.0))
			"xp": pen.text("+%s XP" % num(o.amount), clampf(o.x + 42, 44, 376), o.y - 40, 15, "#bcff8d")
			"bolt":
				var m := Vector2((o.x + o.to.x) / 2 + 12, (o.y + o.to.y) / 2 - 12)
				for w in [8, 3]:
					pen.line(o.x, o.y, m.x, m.y, "#70adff99" if w == 8 else WHITE, w)
					pen.line(m.x, m.y, o.to.x, o.to.y, "#70adff99" if w == 8 else WHITE, w)
			"spark": pen.line(o.x, o.y, o.x - o.vx * .07, o.y - o.vy * .07, o.col, 2.4)
			"ring": pen.ring(o.x, o.y, maxf(.1, o.r * (1 - o.t / .4)), o.col, 4)
			_: diamond(o.x, o.y, 3, o.col)
	pen.restore()


## A long combo warms both sides of the field. It fades with the combo timer.
func _combo_glow() -> void:
	if combo.is_empty() or combo.n < BIG_COMBO or drag:
		return
	var a := minf(1, combo.left / WINDOW_TIME * 2) * (.6 + .15 * sin(time * 8))
	var col := Color("#ffc95a")
	pen.side_fade(0, 100, 44, 600, Color(col, a), Color(col, 0))
	pen.side_fade(W - 44, 100, 44, 600, Color(col, 0), Color(col, a))


func _flare() -> void:
	if combo.is_empty() or combo.n < 2:
		if combo_sum.size() and not drag:
			var fade := minf(1, combo_sum.t / .4)
			pen.box(-150 + 210, 749 - 22, 300, 44, 13, Color("#102823", .96 * fade))
			pen.text("%d 콤보 끝   +%d" % [combo_sum.n, combo_sum.gain], 210, 749, 19, Color(GOLD, fade) if combo_sum.n >= 5 else Color(1, 1, 1, fade))
			return
		if pierce.size():
			pen.text("%d 연타   +%d" % [pierce.n, pierce.gain], 210, 723, 14, GOLD)
		return
	var t := 1 - stamp_time / .32
	var s := 1.0 if drag else 1 + .135 * sin(t * TAU) * (1 - t)
	pen.save()
	pen.translate(210, 749)
	pen.scale(s, s)
	pen.box(-150, -29, 300, 58, 13, "#102823f5")
	pen.text("%d COMBO" % combo.n, -132, -2, 25, GOLD if combo.n >= 5 else WHITE, "left")
	pen.text("한 번에 %d킬" % combo.multi if combo.multi > 1 else "연속 처치", 132, -2, 15, ICE, "right")
	pen.box(-132, 17, 264, 3, 1.5, "#3b5348")
	pen.box(-132, 17, 264 * combo.left / WINDOW_TIME, 3, 1.5, GOLD)
	pen.restore()


# The whole fight, back to front

func _finale_zoom() -> float:
	if finale.is_empty():
		return 0
	var u: float = finale.t / FINALE_TIME
	return finale.n * (smooth(u / .24) - smooth((u - .4) / .6))


func _dim_for_aim() -> void:
	pen.rect(0, 92, W, 728, "#03131c83")


func _fight(guide: Array[Seg]) -> void:
	var aim: Pt = null
	if guide.size():
		aim = guide[-1].exit if guide[-1].exit else guide[-1].b
	var route := _glimpse(guide)
	# The camera moves the whole field. A still copy underneath hides the seam at the edges.
	var cam := not drag and (shake > 0 or zoom > .001 or absf(punch_x) + absf(punch_y) > .05)
	var close := _finale_zoom()
	if cam or close:
		draw_map(field)
	pen.save()
	if close:
		pen.translate(finale.x, finale.y)
		pen.scale(1 + close, 1 + close)
		pen.translate(-finale.x, -finale.y)
	if cam:
		pen.translate(p.x, p.y)
		pen.scale(1 + zoom, 1 + zoom)
		pen.translate(-p.x, -p.y)
		var sx: float = (rnd.call() - .5) * shake
		pen.translate(sx + punch_x, (rnd.call() - .5) * shake + punch_y)
	board_floor()
	if drag:
		_dim_for_aim()
	board_things()
	draw_fire()
	if barrier:
		draw_barrier()
	if ghost:
		pen.save()
		pen.alpha = .64
		hero_art(ghost.x, ghost.y - 7, hero_size(), ghost.seg.b.x < ghost.x)
		pen.restore()
	for e in foes:
		_marks(e)
	var col := tint()
	if combo.size() and combo.n >= 2:
		col = "#ff91a0" if combo.n >= 5 else "#ffbc50"
	pen.save()
	pen.clip(13, 100, 394, 600)
	rush_art(col)
	_draw_pools()
	_draw_quakes()
	for e in foes:
		if e.leap:
			warp_mark(e)
		if e.type != 2:
			_warnings(e)
	pen.restore()
	for o in portals:
		var r := 18 + o.t * 23
		pen.ring(o.x, o.y, r, "#ff997544")
		pen.ring(o.x, o.y, r, RED, 2)
		pen.text("!", o.x, o.y, 22, GOLD)
	_draw_gems()
	_draw_items(route)
	for i in 26:
		pen.ring(28 + 73 * i % 360, 120 + fmod(i * 177 + time * 9, 564), 1 + i % 2 * .6, "#d4ffad55")
	for e in foes:
		if (e.type == 2 or e.guard) and e.t < .58:
			var fan := (10 if e.h <= e.full / 2.0 else 7) if e.guard else 3
			for i in fan:
				_shot_lane(e, (e.fan if e.fan_set else e.angle) + TAU * i / fan if e.guard else e.angle + (i - (fan - 1) / 2.0) * .29, 148)
	_draw_shots()
	if first and not drag:
		pen.box(14, 101, 392, 598, 20, "#10231827")
		pen.dash = 3
		pen.gap = 10
		pen.line(p.x, p.y, 210, 490, ICE, 2)
		pen.line(210, 490, 137, 496, GOLD, 3)
		pen.dash = 0
		star(210, 490, 8, 0, GOLD)
	_ribbon(_glimpse(clone_path()), 9, "#d9b3ff")
	_ribbon(route, width(), "#aaffec")
	if drag:
		_sling()
	if hp > 0:
		_dash_ring()
	for e in foes:
		_draw_enemy(e, route)
	for e in foes:
		if e.aim and (e.type == 7 or e.type == 8 or e.type == 4 and e.bomb):
			lob_art(e)
			if e.echo:
				lob_art(e, e.echo)
	corpse_art()
	if aim and first:
		_reticle(aim.x, aim.y, GOLD)
	if hp > 0:
		_draw_hero(aim, col)
	bump_art()
	act_art()
	_draw_fx()
	if dash and dash.contacts:
		var x := clampf(p.x, 58, 362)
		var y := p.y + (1 if p.y < 199 else -1) * (dash_radius() + (38 if hp_time > 0 or hp == 1 else 20))
		panel_box(x - 35, y - 14, 70, 28, 9, "#11291ef5")
		pen.text("%d HIT" % dash.contacts, x, y, 16, GOLD if dash.contacts > 1 else CREAM)
	pen.restore()
	if hp > 0 or flash > 0:
		var last := .3 + .13 * sin(ui_time * 5) if hp == 1 else 0.0
		vignette(maxf(maxf(last, rage_glow()), pow(clampf(flash / HURT_TIME, 0, 1), .7)) * (.4 if drag else 1.0))
	_hud(route)


## Score and gold puff up for a moment when they grow.
var hud_seen := {"score": 0, "bank": 0}
var hud_pop := {"score": -9.0, "bank": -9.0}


func _hud_puff(key: String, value: int) -> float:
	if value > hud_seen[key]:
		hud_pop[key] = ui_time
	hud_seen[key] = value
	return 1 + .24 * maxf(0, 1 - (ui_time - hud_pop[key]) / .28)


func _hud(route: Array[Seg]) -> void:
	if ui_skin == "toy":
		kit_panel("panel", -24, -40, W + 48, 138, 34)
	else:
		pen.rect(0, 0, W, 92, "#102620")
		# A darker step under the bar gives it a little thickness.
		pen.rect(0, 88, W, 4, "#0a1a15")
	var wave := room + 1 if rest > 0 else room
	if first:
		fit(" ".join(TITLE), 18, 32, 22, 124, WHITE)
	else:
		var puff := _hud_puff("score", score)
		pen.save()
		pen.translate(25, 31)
		pen.scale(.5 * puff, .5 * puff)
		icon("score", 0, 0, GOLD)
		pen.restore()
		pen.save()
		pen.translate(41, 32)
		pen.scale(puff, puff)
		fit(commas(score), 0, 0, 22, 92, WHITE)
		pen.restore()
	pen.text("WAVE %02d" % wave, 203, 29, 20, RED if boss_wave(wave) else WHITE)
	for i in 5:
		if ui_skin == "toy":
			kit_bar("pip_on" if i <= (wave - 1) % 5 else "pip_off", 161 + i * 16, 42, 15, 9)
		else:
			pen.box(162 + i * 16, 45, 13, 5, 2.5, GOLD if i <= (wave - 1) % 5 else "#39534b")
	# A small coin after the dashes when this stretch ends with the merchant.
	if merchant_ahead(wave):
		pen.save()
		pen.translate(253, 47.5)
		pen.scale(.32, .32)
		icon("gold", 0, 0, GOLD)
		pen.restore()
	var coin := _hud_puff("bank", bank)
	var gold_w := pen.measure(commas(bank), 18)
	pen.save()
	pen.translate(344, 31)
	pen.scale(coin, coin)
	pen.text(commas(bank), 0, 0, 18, GOLD, "right")
	pen.restore()
	pen.save()
	pen.translate(344 - gold_w * coin - 15, 31)
	pen.scale(.46 * coin, .46 * coin)
	icon("gold", 0, 0, GOLD)
	pen.restore()
	down(360, 5, 59, 57)
	if ui_skin == "toy":
		kit_panel("card", 364, 10, 48, 50, 16)
	for x in [377, 388]:
		pen.box(x, 21, 5, 20, 2, WHITE)
	pen.restore()
	if mode == "play" or mode == "rest":
		button(360, 5, 59, 57, pause)
	var full := pool_now().is_empty()
	var part := 1.0 if full else clampf(xp / need(), 0, 1)
	# The level sits in a round badge at the head of a thicker bar.
	if ui_skin == "toy":
		kit_bar("track", 60, 62, 249, 22)
		if part > 0:
			kit_bar("fill", 60, 62, maxf(22, 249 * part), 22)
		var b := kit_part("badge")
		pen.part(b[0], b[1], 19, 50, 42, 44)
	else:
		pen.box(64, 66, 241, 12, 6, "#35544b")
		if part > 0:
			pen.box(64, 66, maxf(12, 241 * part), 12, 6, ICE)
			pen.box(70, 68, maxf(0, 241 * part - 12), 3, 1.5, "#d8fff3")
		pen.disc(40, 72, 17, ICE)
		pen.disc(40, 72, 14, "#102620")
	pen.text("Lv", 40, 65, 9, ICE)
	pen.text("%d" % (rank + 1), 40, 76, 15, WHITE)
	pen.text("MAX" if full else "XP  %s / %d" % [num(xp * 4), need() * 4], 401, 72, 14, WHITE, "right")
	var chief: Foe = null
	for e in foes:
		if e.type == 4:
			chief = e
			break
	if chief and not drag:
		var y := 661 if p.y < 177 else 110
		panel_box(72, y, 276, 27, 10, "#152121ef")
		pen.text("BOSS", 102, y + 13, 13, RED if chief.rage else GOLD)
		_life_bar(chief, 132, y + 8, 159)
		pen.text("%d/%d" % [chief.h, chief.full], 319, y + 13, 12, WHITE)
		# The next move hangs under the bar, with its wait running down.
		var next := boss_next(chief)
		var ny := y + 31
		panel_box(130, ny, 160, 21, 8, "#152121ef")
		pen.text("다음  " + next[0], 140, ny + 10.5, 12, ICE if next[0] == "빈틈!" else "#ffb277", "left")
		pen.box(236, ny + 8, 44, 5, 2.5, "#3b5348")
		pen.box(236, ny + 8, 44 * next[1], 5, 2.5, ICE if next[0] == "빈틈!" else "#ffb277")
	# The banner dims the field, but notes between waves stay bright on top of it.
	if rest > 0 and not drag and mode == "rest":
		wave_banner()
	if first and not drag:
		first_guide()
	if msg.size() and msg.end > clock and not drag:
		var top := 167.0 if chief else 109.0
		if msg.get("line", ""):
			panel_box(63, top, 294, 62, 15, "#0a1828f2")
			pen.text(msg.t, 210, top + 20, 16, msg.col)
			pen.text(msg.line, 210, top + 43, 14, CREAM)
		else:
			panel_box(83, top, 254, 39, 15, "#0a1828f2")
			pen.text(msg.t, 210, top + 19, 16, msg.col)
	for c in crowns:
		pen.save()
		pen.alpha = clampf((.8 - c.t) / .25, 0, 1)
		pen.translate(c.x, c.y)
		pen.rotate(c.t * 9 * signf(c.vx))
		pen.scale(2.0, 2.0)
		_crown(0, 0, c.get("rank", 0))
		pen.restore()
	_combo_glow()
	if not first or drag:
		_flare()
	if first and not drag:
		pen.fade_rect(0, 687, W, 133, "#10262000", "#102620ee")
		pen.text("누르고 있으면 시간이 멈춰요", 210, 748, 16, WHITE)
	elif drag:
		_item_preview(route)
	if not first and mode != "rest" and prize.size() and prize.until > time and not drag:
		var y := 628 if p.y < 260 else 212
		panel_box(96, y - 17, 228, 34, 10, "#11291ef5")
		pen.text("%s   %s  +%d" % [prize.get("head", "완벽한 돌진"), prize.why, prize.get("n", 150)], 210, y, 15, GOLD if prize.get("head") != "아슬아슬" else ICE)
	_hit_bar()
	if mode == "dying" or mode == "revive":
		death_art()
	if mode == "revive":
		revive_ui()
	if mode == "pick":
		pick_ui()
