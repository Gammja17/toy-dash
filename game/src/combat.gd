extends "res://src/board.gd"
## The fight: waves, enemies, damage, pickups, augments and the touch controls.

const GUARD_WAIT := .4
const SLAM_R := 72.0
const SLAM_TIME := 1.15
const SLAM_DAZE := 1.35
const SLAM_EVERY := 4.6
const GUARD_SPEED := 2.4
const NONE := -99.0

var paired: Array[Foe] = []
## Milliseconds for the touch trace. Tests replace it with their own clock.
var now_ms: Callable = func() -> float: return Time.get_ticks_usec() / 1000.0


# A run

func start(kit := {}) -> void:
	run_kit = kit
	board_run = {}
	gold_part = 0
	revived = false
	demise = {}
	reset_bumps()
	pending_tone = {}
	last_tone = -1
	land = {}
	reward = {}
	record = 0
	buttons = []
	xp = 0
	rank = 0
	stock = 0
	rest = 0
	last_chirp = -1
	streak = 0
	pulls = []
	gems = []
	pools = []
	quakes = []
	items = []
	hp_time = 0
	cap = 6 if power() == 5 else 5
	hp = cap
	score = 0
	room = 0
	swipes = 0
	kills = 0
	dodges = 0
	dodge_at = -9.0
	chest_due = false
	clean_waves = 0
	clean_run = 0
	spawned = 0
	high_before = high
	cheered = false
	combo_sum = {}
	crowns = []
	sum_best = 0
	run_elites = 0
	run_buys = 0
	run_missions = 0
	elites_told = []
	rerolls = REROLLS
	earned = 0
	run_time = 0
	levels.fill(0)
	perks = []
	time = 0
	first = not kit.get("skip", false)
	if kit.get("skip", false):
		room = 4
		rank = SKIP_RANK
		stock = SKIP_RANK
	var aug: int = kit.get("aug", -1)
	if aug >= 0 and LIMIT[aug] > 0:
		levels[aug] = 1
		perks = [aug]
	var today: Dictionary = kit.get("daily", {})
	if today.size():
		first = false
		room = today.start - 1
		rank = floori(room * .8)
		stock = rank
		if today.rule == "augs":
			for k in today.augs:
				levels[k] = 1
				perks.append(k)
		if today.rule == "glass":
			cap = 3
			hp = cap
		run_kit.mult = 1.5 if today.rule == "glass" else 1.3 if today.rule == "crowd" else 1.0
		run_kit.dash = today.rule == "dash"
		run_kit.gold = false
	# Greed held from the start costs its hearts too.
	cap = maxi(2, cap - greed())
	hp = cap
	drag = null
	dash = null
	punch_x = 0
	punch_y = 0
	zoom = 0
	hero_flash = 0
	finale = {}
	shove = {}
	acts = []
	corpses = []
	p = Pt.new(210, 607)
	foes = []
	shots = []
	fx = []
	trail = []
	stun = 0
	inv = 0
	shake = 0
	flash = 0
	msg = {}
	next_wave()


func fresh() -> void:
	charges = slots()
	refill = 0
	charge_pulse = 0
	phase = 0
	locked = 0
	burst = 0


func next_wave() -> void:
	for e in paired:
		e.twin = null
	paired = []
	end_combo()
	stamp_time = 0
	pops = []
	pierce = {}
	fresh()
	mode = "play"
	room += 1
	wave_hurt = false
	mission("wave", room, true)
	# Each hero's first trip to wave 10 pays once.
	if room == HERO_GOAL and hero_best[hero] < HERO_GOAL and not first and not run_kit.has("daily"):
		pay(HERO_PRIZE)
		note("%s 첫 웨이브 %d  +%d G" % [CAST[hero][0], HERO_GOAL, HERO_PRIZE])
	items = items.filter(func(o: Item) -> bool: return o.wave + 1 >= room)
	boss = boss_wave(room)
	wave_from = clock
	if not boss:
		drop_king()
	portals = []
	spawn_timer = .62
	rebuild()
	ghost = null
	spawn_left = 0 if boss else mini(36, 5 + 2 * room)
	if run_kit.get("daily", {}).get("rule") == "crowd":
		spawn_left = spawn_left * 3 / 2
	spawn_count = 1 if boss else spawn_left
	if first:
		enemy(1, 232, 467, 1.6)
		enemy(1, 105, 496, 2)
		enemy(2, 102, 201, 1.1)
		spawn_left -= 3
	elif room == 2:
		# Place a target on the reflected line, whichever side the previous wave ended on.
		var sy := -1 if p.y > 401 else 1
		var sx := -1 if p.x > 210 else 1
		var x := clampf(p.x, 105, 315)
		var y := p.y + sy * 175
		var far := hypot(p.x - x, p.y - y)
		var nx := (p.x - x) / far
		var ny := (p.y - y) / far
		var ax := x - ny * 12 * sx * sy
		var ay := y + nx * 12 * sx * sy
		var run := hypot(ax - p.x, ay - p.y)
		var vx := (ax - p.x) / run
		var vy := (ay - p.y) / run
		var l := sqrt(31 * 31 - 144)
		var bx := ax - l * vx
		var by := ay - l * vy
		var dot := (vx * (bx - x) + vy * (by - y)) / 961
		_portal(6, x, y, .58)
		_portal(1, bx + 108 * (vx - 2 * dot * (bx - x)), by + 108 * (vy - 2 * dot * (by - y)), .58)
		spawn_left -= 2
		summon()
	elif room == 6:
		var y := 310.0 if p.y > 401 else 490.0
		_portal(10, 210, y, .58)
		_portal(2, 210, y + (-88 if y < 400 else 88), .58)
		spawn_left -= 2
		summon()
	elif boss:
		sample("creature_roar_01", .17)
		summon(4)
		if room >= 10:
			summon(3)
		summon(1)
		spawn_timer = 3.4
	else:
		for i in 3:
			summon()
	if not first and not boss and room >= 4 and room % 3 == 1:
		_golden()
	if not first and not boss and INTRO.has(room) and KIND_TIPS.has(INTRO[room]):
		note("새 적  " + KINDS[INTRO[room]][0], GOLD, KIND_TIPS[INTRO[room]], 2.6)
	elif not first and not boss and band_line():
		note("적이 강해져요", RED, band_line(), 2.6)
		chime([392, 523, 392], .06, .04)
	_daily_goal()
	save()
	feats_check()


## Reaching the goal wave of today's challenge pays once a day.
func _daily_goal() -> void:
	var today: Dictionary = run_kit.get("daily", {})
	if today.is_empty() or room < today.goal or daily_paid or daily_day != today.day:
		return
	var prize := daily_prize()
	daily_streak = daily_run() + 1
	daily_last_win = today.day
	daily_paid = true
	daily_wins += 1
	bank += prize
	earned += prize
	note("오늘의 도전 성공  +%d G" % prize, GOLD, "연속 %d일째" % daily_streak if daily_streak > 1 else "", 2.0)
	sample("handleCoins", .2)


func _portal(type: int, x: float, y: float, t: float, mini := false) -> void:
	var o := Portal.new(x, y)
	o.type = type
	o.mini = mini
	o.t = t
	portals.append(o)


func _special_spawn() -> int:
	var active := []
	for o in foes:
		if o.type >= 5:
			active.append(o.type)
	for o in portals:
		if o.type >= 5:
			active.append(o.type)
	var allowed := []
	for wave in INTRO:
		if wave <= room and INTRO[wave] != 12 and not active.has(INTRO[wave]):
			allowed.append(INTRO[wave])
	if allowed.is_empty() or active.size() >= (1 if room < 4 else 2 if room < 8 else 3 if room < 16 else 4 if room < 24 else 5):
		return 0
	if active.is_empty() or rnd.call() < .4 + minf(.3, maxi(0, room - 10) * .015):
		return allowed[int(rnd.call() * allowed.size())]
	return 0


func summon(type := 0) -> void:
	# From wave 26 a second big one walks in half way through ordinary waves.
	var mini := not type and (room % 5 == 3 and spawn_left == spawn_count - 1 or room >= 26 and not boss and spawn_left * 2 == spawn_count)
	if not type:
		spawn_left -= 1
		var n: float = rnd.call()
		if mini:
			type = 5 if room % 10 == 3 else 9
		else:
			if spawn_left == spawn_count - 1:
				type = INTRO.get(room, 0)
			if not type:
				type = _special_spawn()
			if not type:
				type = 3 if room >= 2 and n < .24 else 2 if n < .48 else 1
	var pos: Pt
	var far := -1.0
	for j in 40:
		var x: float = 60 + rnd.call() * 300
		var q := Pt.new(x, 165 + rnd.call() * 455)
		keep(q, 51 if type == 6 else 54 if type == 4 else 10)
		var gap := span(q, p) * .55
		for o in portals:
			gap = minf(gap, span(o, q))
		for o in foes:
			gap = minf(gap, span(o, q))
		if gap > far:
			far = gap
			pos = q
		if gap > 104:
			break
	_portal(type, pos.x, pos.y, .78 if boss else .58, mini)


func enemy(type: int, x: float, y: float, t: float, mini := false) -> void:
	var life: int = boss_life() if type == 4 else foe_life(type)
	if mini:
		life = big_life()
	var e := Foe.new(x, y)
	keep(e, 48 if type == 6 else 53 if type == 4 else 6)
	e.type = type
	e.mini = mini
	e.t = t
	e.guard = type == 4 and guard_wave(room)
	e.h = life
	e.full = life
	e.r = 32.0 if type == 4 or mini else 19.0
	e.cd = KINDS[type][2] * fury() if KINDS.has(type) else [0, 2, 2.4, 3, 1.7][type] * maxf(.56, 1 - room * .018 + maxi(0, 5 - room) * .105)
	e.angle = atan2(p.y - e.y, p.x - e.x)
	foes.append(e)
	e.side = 1 if (foes.size() + room) % 2 else -1
	if room >= ELITE_FROM and not first and type != 4 and type != 12 and not mini:
		spawned += 1
		var every := elite_every()
		if spawned % every == 0:
			e.elite = true
			e.h *= 2
			e.full *= 2
			e.rank = (spawned / every) % 3
			e.shell = e.rank == 2
			e.born = clock
			chime([1175, 1568], .07, .03)
			# Veterans who have beaten plenty of elites know them already.
			if life_elites < ELITE_TIPS_UNTIL and not elites_told.has(e.rank):
				elites_told.append(e.rank)
				note(ELITE_TIPS[e.rank][0], CROWN_INK[e.rank], ELITE_TIPS[e.rank][1], 2.2)
	if type == 12:
		var other := e.copy()
		other.x = e.x - 99 if e.x > 210 else e.x + 99
		other.t = t + .45
		other.twin = e
		keep(other, 7)
		e.leader = true
		e.twin = other
		foes.append(other)
		paired.append_array([e, other])


func spawns(dt: float) -> void:
	run_time += dt
	spawn_timer -= dt
	var count := portals.size() + foes.size()
	if not boss and count == 1 and portals.is_empty() and spawn_left:
		spawn_timer = minf(spawn_timer, .22)
	if boss:
		if spawn_timer <= 0 and count < 5 and foes.any(func(f: Foe) -> bool: return f.type == 4):
			summon(1)
			spawn_timer = 3.2
	elif spawn_left and count < crowd_cap() and (spawn_timer <= 0 or not count):
		for i in mini(spawn_left, mini(mini(4, 2 + room / 6), crowd_cap() - count)):
			summon()
		spawn_timer = maxf(.95, 1.95 - room * .07 + maxi(0, 5 - room) * .17)
	for f in portals:
		f.t -= dt
		if dash and f.t <= 0 and f.type in [4, 6, 13]:
			f.t = .01
		if f.t > 0:
			continue
		arrival(f.type)
		var had := foes.size()
		enemy(f.type, f.x, f.y, 1.3 + rnd.call() * .8 + maxi(0, 5 - room) * .16, f.mini)
		for e: Foe in foes.slice(had):
			e.enter = .22
			sprite_effect(e.x, e.y + e.r * .6, 0, e.r * 4)
			if e.mini or e.type == 4:
				act("warpIn", e.x, e.y)
				shake = maxf(shake, 6)
	portals = portals.filter(func(f: Portal) -> bool: return f.t > 0)


## A golden teeth appears on the far side of the field.
func _golden() -> void:
	enemy(1, 210, 215 if p.y > 401 else 590, .6)
	var e: Foe = foes[-1]
	e.gold = true
	e.elite = false
	e.rank = 0
	e.shell = false
	e.h = 2
	e.full = 2
	e.flee = GOLD_STAY
	act("warpIn", e.x, e.y)


## It never attacks. It runs from the player and leaves when its time is up.
func _step_gold(e: Foe, dt: float, moving: bool) -> void:
	e.flee -= dt
	if e.flee <= 0:
		act("warpOut", e.x, e.y)
		e.h = 0
		return
	if moving or e.blink > 0:
		return
	e.stride += dt
	# It heads for the spot across the middle from the player, inside the walls, so it stays in sight.
	var gx := clampf(420 - p.x, 90, 330)
	var gy := clampf(800 - p.y, 230, 600)
	var dx := gx - e.x
	var dy := gy - e.y
	var r := hypot(dx, dy)
	var side := 50 * sin(e.stride * 2.3)
	var go := minf(GOLD_SPEED, r * 3)
	if r > 1:
		e.x += dt * (dx * go - dy * side) / r
		e.y += dt * (dy * go + dx * side) / r
	keep(e, 6)
	e.angle = atan2(p.y - e.y, p.x - e.x)


func rest_now() -> void:
	clear_barrier()
	pools = []
	quakes = []
	shots = []
	portals = []
	msg = {}
	shake = 0
	flash = 0
	add_score(50 * hp)
	pay(15 if boss else 2)
	if boss and not first:
		chest_due = true
		boss_took = clock - wave_from
	# A wave cleared without a scratch pays a little extra.
	if not wave_hurt and not first:
		clean_waves += 1
		clean_run += 1
		add_score(CLEAN_SCORE * room)
		var coins := clean_gold()
		pay(coins)
		note("무사 통과 %d연속  +%d G" % [clean_run, coins] if clean_run > 1 else "무사 통과  +%d G" % coins, ICE)
	elif not first:
		clean_run = 0
	fresh()
	rest = REST_TIME
	mode = "rest"
	beep(500, 1400, .45)
	# The arena moves first in full view, then the wave banner dims it.
	if index_for(room + 1) != field:
		rest += .95
		begin_morph(index_for(room + 1))


## Clean waves in a row pay one more each, up to the cap.
func clean_gold() -> int:
	return CLEAN_GOLD + mini(clean_run - 1, CLEAN_STEPS)


## Count towards today's missions. Kinds that keep a best value pass top = true.
func mission(kind: String, n: int, top := false) -> void:
	# Daily runs start part way in, so their waves do not count.
	if first or kind == "wave" and run_kit.has("daily"):
		return
	var list := missions_today()
	for i in 3:
		var m: Array = MISSIONS[list[i]]
		if m[0] != kind or mission_paid[i]:
			continue
		mission_got[i] = maxi(mission_got[i], n) if top else mission_got[i] + n
		if mission_got[i] >= m[2]:
			mission_got[i] = m[2]
			mission_paid[i] = true
			run_missions += 1
			bank += MISSION_GOLD
			earned += MISSION_GOLD
			if not mission_paid.has(false):
				bank += MISSION_ALL
				earned += MISSION_ALL
				note("오늘의 임무 모두 완료  +%d G" % (MISSION_GOLD + MISSION_ALL), GOLD, "%s %d" % [m[1], m[2]], 2.0)
				chime([523, 659, 784, 1046, 1318], .07, .05)
			else:
				note("오늘의 임무 완료  +%d G" % MISSION_GOLD, GOLD, "%s %d" % [m[1], m[2]], 1.6)
				chime([659, 784, 1046], .06, .04)


func pay(n: float) -> void:
	gold_part += n * (1 + GREED_GOLD * greed()) * (1.5 if run_kit.get("gold", false) else 1.0) * (1.25 if power() == 7 else 1.0) * (2.0 if run_kit.get("daily", {}).get("rule") == "rich" else 1.0)
	var coins := floori(gold_part)
	gold_part -= coins
	bank += coins
	earned += coins
	save()


# Charges, combos, pickups

func gain(dt: float) -> void:
	if (not dash or dt == 0) and charges < slots():
		refill += dt
		if refill >= delay():
			refill -= delay()
			charges += 1
			charge_pulse = .16
			if charges == slots():
				refill = 0
			if charges == 1:
				chime([659, 988], .055, .029)
	phase -= dt
	locked -= dt
	charge_pulse = maxf(0, charge_pulse - dt)


func chain(e: Foe) -> void:
	var n: int = combo.n + 1 if combo.size() and combo.left > 0 else 1
	if dash:
		burst += 1
	var from: int = combo.get("from", score) if n > 1 else score
	combo = {"n": n, "left": WINDOW_TIME, "multi": burst if dash else 0, "from": from}
	record = maxi(n, record)
	mission("combo", n, true)
	best_combo = maxi(best_combo, n)
	var o := Pop.new(e.x, e.y)
	o.n = n
	o.col = "#ff93ad" if n >= 5 else "#ffbc52" if n >= 3 else "#fff1a7"
	if dash and dash.path.size():
		var seg := dash.path[0]
		o.angle = atan2(seg.b.y - seg.a.y, seg.b.x - seg.a.x)
	else:
		o.angle = atan2(e.y - p.y, e.x - p.x)
	o.badge = _badge_position(e, o.angle, n)
	pops.append(o)
	if pops.size() > 12:
		pops.pop_front()
	shake = minf(6, n + 2)
	tone(n, e.x)
	if n >= 2:
		stamp_time = .32


## Pick a free spot once. A moving target must not make labels jump sides.
func _badge_position(e: Foe, angle: float, n: int) -> Pt:
	if n < 2:
		return null
	for turn in [1, -1, .62, -.62, 1.38, -1.38]:
		var a: float = angle + turn * (1 if n % 2 else -1) * PI / 2
		var q := Pt.new(e.x + cos(a) * 52, e.y + sin(a) * 52)
		if q.x < 34 or q.x > 386 or q.y < 133 or q.y > 677 or span(p, q) < 50:
			continue
		if foes.any(func(f: Foe) -> bool: return f.h > 0 and span(q, f) < f.r + 23):
			continue
		if pops.any(func(o: Pop) -> bool: return o.badge and span(q, o.badge) < 34):
			continue
		return q
	return null


## Close the combo and, if it was a good one, show what it earned.
func end_combo() -> void:
	if combo.size() and combo.n >= COMBO_SUM:
		combo_sum = {"n": combo.n, "gain": score - combo.from, "t": 1.4}
		sum_best = maxi(sum_best, combo_sum.gain)
	combo = {}


func tick_chain(dt: float) -> void:
	for c in crowns:
		c.t += dt
		c.x += c.vx * dt
		c.y += c.vy * dt
		c.vy += 900 * dt
	crowns = crowns.filter(func(c: Dictionary) -> bool: return c.t < .8)
	if combo_sum.size():
		combo_sum.t -= dt
		if combo_sum.t <= 0:
			combo_sum = {}
	if combo.size():
		combo.left -= dt
		if combo.left <= 0:
			end_combo()
	stamp_time = maxf(0, stamp_time - dt)
	for o in pops:
		o.life -= dt
	pops = pops.filter(func(o: Pop) -> bool: return o.life > 0)
	if pierce.size():
		pierce.left -= dt
		if pierce.left <= 0:
			pierce = {}


func _item(e: Pt, value: int, at: Pt) -> void:
	var o := Item.new(at.x, at.y)
	o.value = value
	o.wave = room
	o.born = swipes
	o.at = time
	o.ox = e.x
	o.oy = e.y
	items.append(o)


func drop(e: Foe) -> void:
	var roll: float = rnd.call()
	var value := 2 if e.type == 4 else 1 if e.mini else 0 if roll < .03 else -1
	if value >= 0:
		_item(e, value, Pt.new(clampf(e.x + (-26 if e.x > 210 else 26), 35, 385), clampf(e.y, 130, 670)))
	var total := 6 if e.type == 4 else 2 if e.type == 3 else 1
	var count := mini(12, total * 4)
	var angle: float = rnd.call() * TAU
	for i in count:
		var q: Gem
		for j in 10:
			var a: float = angle + TAU * i / count + (rnd.call() - .5) * .34 + j * 2.4
			var radius: float = 23 + rnd.call() * 32 + i % 2 * 13 + (13 if count == 12 else 0)
			q = Gem.new(e.x + cos(a) * radius, e.y + sin(a) * radius)
			keep(q, 9)
			var clear := true
			for g in range(maxi(0, gems.size() - 24), gems.size()):
				if span(q, gems[g]) < 19:
					clear = false
					break
			if clear:
				break
		q.v = float(total) / count
		q.ox = e.x
		q.oy = e.y
		q.at = time
		q.span = .19 + .09 * rnd.call()
		q.lift = 12 + rnd.call() * 16
		q.style = i % 3
		gems.append(q)


func usable(o: Item) -> bool:
	return hp < cap if o.value else gems.size() > 0


## Without a stretch of path, only what the hero is standing on.
func collect(a: Pt = null, d := 0.0) -> void:
	if items.is_empty() and gems.is_empty():
		return
	var n := 0.0
	var magnet := false
	var left: Array[Item] = []
	for o in items:
		if o.born == swipes or not usable(o) or (near(o, a, p, d) if a else span(o, p)) > width() + 16:
			left.append(o)
		elif o.value:
			var amount := mini(cap - hp, o.value)
			hp += amount
			hp_time = 2
			note("체력 +%d" % amount, "#ff96ab")
			impact(o.x, o.y, 2, "#ff647e")
			beep(550, 1100, .22)
		elif magnet:
			left.append(o)
		else:
			magnet = true
			note("경험치 모두 흡수", "#73caff")
			impact(o.x, o.y, 3, "#73caff")
	items = left
	var kept: Array[Gem] = []
	var radius := width() + 11
	for g in gems:
		if not magnet and (time - g.at < g.span or (near(g, a, p, d) if a else span(p, g)) > radius):
			kept.append(g)
			continue
		if pulls.size() < 32:
			var o := Pull.new()
			o.g = g
			o.start = time
			o.span = .27 if magnet else .115
			pulls.append(o)
		n += g.v
	gems = kept
	if not n:
		return
	var popup: Fx = null
	for o in fx:
		if o.kind == "xp" and o.t > .22:
			popup = o
			break
	if popup:
		popup.t = .4
		popup.x = p.x
		popup.y = p.y
	else:
		popup = add_fx("xp", p.x, p.y)
		popup.vy = -65
	popup.amount += 4 * n
	xp += n
	streak = (streak + 1) % 8 if time - last_chirp < .28 else 0
	last_chirp = time
	sample("item_gem_01", .076, 1.06 + .085 * streak, .035, "pickup")
	if n >= 1 or streak == 4:
		pluck(1175, .11, .016, "sine", .036, 1568)
	while xp >= need() and pool_now().size():
		xp -= need()
		act("level", p.x, p.y + 10)
		rank += 1
		stock += 1
		beep(730, 1640, .32)


# Augments

## Swap the three cards for others, once a run. The first two guided picks stay as they are.
func can_reroll() -> bool:
	return rerolls > 0 and mode == "pick" and choices.size() and choices[0] >= 0 and rank - stock >= 2


func reroll() -> void:
	if not can_reroll():
		return
	rerolls -= 1
	var pool := pool_now().filter(func(i: int) -> bool: return not choices.has(i))
	var old := choices.duplicate()
	choices = []
	while pool.size() and choices.size() < 3:
		choices.append(pool.pop_at(int(rnd.call() * pool.size())))
	# Too few new ones left: fill up with the old cards.
	for i in old:
		if choices.size() < 3 and not choices.has(i):
			choices.append(i)
	buttons = []
	reveal = ui_time
	sample("reveal", .6, 1.15)


func choose(chained := false) -> void:
	if not stock or dash or drag or not mode in ["play", "rest"]:
		return
	var pool := pool_now()
	choices = []
	var add := func(i: int) -> void:
		if pool.has(i) and choices.size() < 3:
			pool.erase(i)
			choices.append(i)
	var prior := pool.filter(func(i: int) -> bool: return levels[i] > 0)
	if rank - stock == 0:
		for i in [7, 5, 8]:
			add.call(i)
	elif rank - stock == 1:
		for i in [16, 15, 14]:
			add.call(i)
	else:
		if prior.size():
			add.call(prior[int(rnd.call() * prior.size())])
		var build := [8, 11, 12, 13, 14, 15, 16, 17, 19, 20]
		add.call(build[int(rnd.call() * build.size())])
	while pool.size() and choices.size() < 3:
		add.call(pool[int(rnd.call() * pool.size())])
	if choices.is_empty():
		stock = 0
		return
	buttons = []
	back = mode
	mode = "pick"
	reveal = ui_time
	if not chained:
		sample("reveal", .6)


func open_chest() -> void:
	chest_due = false
	choices = [CHEST_GOLD, MERCH_HEART, MERCH_LEVEL] if merchant_wave() else [CHEST_GOLD, CHEST_HEART, CHEST_LEVEL]
	if merchant_wave():
		chime([1319, 1047], .16, .05)
	buttons = []
	back = mode
	mode = "pick"
	reveal = ui_time
	sample("reveal", .6, .9)


func merchant_line() -> String:
	return MERCH_LINES[(room / 10 - 1) % MERCH_LINES.size()]


## Whether the five waves holding this one end with the merchant.
static func merchant_ahead(n: int) -> bool:
	@warning_ignore("integer_division")
	var end := ((n - 1) / 5 + 1) * 5
	return end >= 10 and end % 10 == 0


func merchant_wave() -> bool:
	return room >= 10 and room % 10 == 0


## What a merchant's card costs, and whether it can be had now.
func price(k: int) -> int:
	return MERCH_HEART_COST if k == MERCH_HEART else MERCH_LEVEL_COST if k == MERCH_LEVEL else 0


func can_buy(k: int) -> bool:
	return bank >= price(k) and (k != MERCH_LEVEL or pool_now().size() > 0)


func chest_gold() -> int:
	return 20 + 2 * room


## What a chest gives. A level chest with nothing left to learn pays gold instead.
func open_reward(k: int) -> void:
	if k == CHEST_GOLD or k == CHEST_LEVEL and pool_now().is_empty():
		pay(chest_gold())
		note("골드 주머니  +%d G" % chest_gold())
	elif k == MERCH_HEART:
		run_buys += 1
		life_buys += 1
		bank -= MERCH_HEART_COST
		cap += 1
		hp = cap
		hp_time = 2
		note("큰 하트  ♥ %d / %d" % [hp, cap], "#ff8079", "-%d G" % MERCH_HEART_COST)
	elif k == MERCH_LEVEL:
		run_buys += 1
		life_buys += 1
		bank -= MERCH_LEVEL_COST
		rank += 2
		stock += 2
		note("강화 두 번", ICE, "-%d G" % MERCH_LEVEL_COST)
	elif k == CHEST_HEART:
		if hp >= cap:
			cap += 1
		hp = mini(cap, hp + 2)
		hp_time = 2
		note("하트 상자  ♥ %d / %d" % [hp, cap], "#ff8079")
	else:
		rank += 1
		stock += 1
		note("강화 상자", ICE)


func take(k: int) -> void:
	if mode != "pick" or not choices.has(k):
		return
	if k < 0 and not can_buy(k):
		sample("metal_01", .1, .6)
		return
	if k < 0:
		buttons = []
		mode = back
		life_chests += 1
		mission("chests", 1)
		open_reward(k)
		feats_check()
		sample("reveal", .6, 1.25)
		if stock:
			choose(true)
		return
	var last := slots()
	var part := refill / delay()
	levels[k] += 1
	stock -= 1
	if k == 18:
		cap = maxi(2, cap - 1)
		hp = mini(hp, cap)
		hp_time = 2
	if not perks.has(k):
		perks.append(k)
	charges += slots() - last
	refill = part * delay()
	if pool_now().is_empty():
		stock = 0
	buttons = []
	mode = back
	sample("reveal", .6, 1.25)
	best_pairs = maxi(best_pairs, pairs_done())
	feats_check()
	var mate := pair_of(k)
	if levels[k] == 1 and mate >= 0:
		note("궁합 완성  점수 +%d%%" % roundi(PAIR_SCORE * 100 * pairs_done()), GOLD, "%s + %s" % [AUGMENTS[mate], AUGMENTS[k]], 2.2)
		chime([659, 880, 1175], .06, .04)
	else:
		note("%s  Lv.%d" % [AUGMENTS[k], levels[k]], ICE)
	if stock:
		choose(true)


func shoot(n := -1, capped := false) -> void:
	if n < 0:
		n = levels[3]
		capped = true
	if capped and dash:
		n = mini(n, star_cap() - dash.stars)
		dash.stars += maxi(0, n)
	if n <= 0:
		return
	var targets := foes.filter(func(e: Foe) -> bool: return e.h > 0)
	if targets.is_empty():
		return
	targets.sort_custom(func(a: Foe, b: Foe) -> bool: return span(a, p) < span(b, p))
	for j in n:
		var t: Foe = targets[j % targets.size()]
		var a: float = atan2(t.y - p.y, t.x - p.x) + (j - (n - 1) / 2.0) * .32
		var o := _shot(p, a, 390)
		o.own = true
		o.target = t
		o.magic = true


func _shot(at: Pt, a: float, speed: float, owner: Foe = null) -> Shot:
	var o := Shot.new(at.x, at.y)
	o.vx = cos(a) * speed
	o.vy = sin(a) * speed
	o.owner = owner
	shots.append(o)
	return o


func reflect(o: Shot) -> void:
	var target: Foe = null
	for e in foes:
		if e.h > 0 and (not target or span(e, o) < span(target, o)):
			target = e
	var a := atan2(target.y - o.y, target.x - o.x) if target else atan2(-o.vy, -o.vx)
	o.vx = cos(a) * 520
	o.vy = sin(a) * 520
	o.own = true
	impact(o.x, o.y, 1, GOLD)
	beep(840, 1540)
	add_score(10)


# Damage

func push(angle: float, speed: float) -> void:
	shove = {"x": cos(angle) * speed, "y": sin(angle) * speed, "t": .2}


func kick(x: float, y: float, n: float) -> void:
	punch_x = clampf(punch_x + x * n, -12, 12)
	punch_y = clampf(punch_y + y * n, -12, 12)


func hurt(moving: bool, why := "알 수 없는 공격", src: Pt = null, poison := false, angle := NONE) -> void:
	# A blow that reaches the hero mid-dash is a dodge at the last moment. Bullets count as a barrage instead.
	if moving and phase <= 0 and inv <= 0 and hp > 0 and not poison and angle == NONE and time - dodge_at > 1:
		dodge_at = time
		dodges += 1
		life_dodges += 1
		mission("dodges", 1)
		feats_check()
		var bonus := DODGE_SCORE * room
		add_score(bonus)
		prize = {"why": "회피 성공", "until": time + 1.05, "n": bonus, "head": "아슬아슬"}
		chime([880, 1175], .04, .025)
	if moving or phase > 0 or inv > 0 or hp <= 0:
		return
	hp -= 1
	buzz(70)
	wave_hurt = true
	hp_time = 2
	inv = .85
	flash = HURT_TIME
	shake = 11
	hero_flash = .16
	beep(180, 48, .32, .11)
	haptic(45)
	act("heart", p.x, p.y - 64)
	if hp:
		stun = maxf(stun, .05 if poison else .1)
		zoom = maxf(zoom, .03)
		if not poison:
			push(angle if angle != NONE else atan2(p.y - src.y, p.x - src.x) if src and span(p, src) > 1 else PI / 2, 520)
	particles(p.x, p.y, "#db8aff" if poison else RED)
	if poison:
		note("물웅덩이  −1", "#dda0ff")
	if hp == 1:
		note("마지막 하트", RED)
	if not hp:
		demise = {"x": p.x, "y": p.y, "src": Pt.new(src.x, src.y) if src else null, "why": why, "t": ui_time}
		mode = "dying"
		drag = null
		dash = null
		pressed = {}
		ghost = null
		buttons = []
		msg = {}
		save()
		pending_tone = {}
		sample("death", .6)


func revive_cost() -> int:
	return 30 + 5 * room


func end_death() -> void:
	buttons = []
	mode = "revive" if not revived and bank >= revive_cost() else "lost"
	if mode == "lost":
		board_submit()


## One paid second chance per run.
func revive() -> void:
	if mode != "revive" or bank < revive_cost():
		return
	bank -= revive_cost()
	revived = true
	hp = 3
	hp_time = 2
	inv = 2.5
	shots = []
	pools = []
	quakes = []
	shake = 0
	flash = 0
	for e in foes:
		e.aim = null
		e.rush = null
		e.rounds = 0
		e.swing = false
		e.volley = null
		e.t = maxf(e.t, 1.6)
	fresh()
	demise = {}
	buttons = []
	mode = "play"
	impact(p.x, p.y, 5, GOLD)
	save()
	sample("revive", .6)


func give_up() -> void:
	buttons = []
	mode = "lost"
	save()
	board_submit()


func harm(e: Foe, n: int, source: Pt, direct := false) -> void:
	if not vulnerable(e, source) or ward(e) or e.type == 12 and not direct or e.h <= 0:
		return
	# A tough elite's shell takes the first hit and breaks.
	if e.shell:
		e.shell = false
		e.blink = .13
		# Shake and particles stay as they were: both draw on the shared random numbers.
		shake = 4
		var mid := e.y - e.r * .55
		particles(e.x, mid, "#c9a6ff", 12)
		act("ring", e.x, mid, {"col": CROWN_INK[2], "r": e.r * 3.2})
		sample("metal_01", .16, .7)
		chime([392, 330], .05, .035)
		if not levels[19]:
			return
	var before := e.h
	e.h -= n
	if not direct and e.h > 0:
		sprite_effect(e.x, e.y, 1, e.r * 4)
	# A gold-crowned elite rings like a piggy bank when it takes a hit and stands.
	if e.elite and e.rank == 0 and e.h > 0:
		act("ring", e.x, e.y - e.r * .55, {"col": CROWN_INK[0], "r": e.r * 2.0})
		chime([1568, 2093], .04, .03)
	if e.guard and e.h > 0 and ceili(before * 4.0 / e.full) > ceili(e.h * 4.0 / e.full):
		e.volley = Timed.new(e.x, e.y)
		e.volley.t = .45
		if not e.leap:
			e.warp = true
	if e.guard and not e.rage and e.h > 0 and e.h <= e.full / 2.0:
		_enrage(e)
	elif e.type == 4 and not e.guard and not e.rage and e.h > 0 and e.h <= e.full / 2.0:
		_enrage_box(e)
	var far := span(e, source)
	if not far:
		far = 1
	e.kick = Pt.new((e.x - source.x) / far, (e.y - source.y) / far)
	e.blink = .13
	shake = 4
	if e.mini:
		particles(e.x, e.y, "#bad2dc", 9)
		sample("metal_01", .12, .86)
	elif e.h > 0 and not direct:
		particles(e.x, e.y, RED, 8)
	if not direct:
		strike(e.x, burst, e.h <= 0)
	if e.h > 0:
		return
	if e.mini:
		stun = .095
	if dash and e.elite:
		dash.crowned += 1
	if dash and direct:
		dash.kos += 1
		if dash.ric:
			dash.bank_kill = true
	if e.type == 11:
		impact(e.x, e.y, 4, GOLD)
		beep(170, 50)
		var wave := add_fx("ring", e.x, e.y)
		wave.r = 98
		wave.col = GOLD
		for o in foes:
			if o != e and o.h > 0 and span(o, e) < 98:
				harm(o, 2, e)
	var big := e.type == 4 or e.mini
	var speed := 260.0 if big else 470.0 + 30 * mini(5, burst)
	if corpses.size() < 8:
		var body := Corpse.new()
		body.e = e.copy()
		body.vx = e.kick.x * speed
		body.vy = e.kick.y * speed
		body.life = .46 if big else .27
		body.spin = (-1 if e.kick.x < 0 else 1) * (.7 if big else 3.4)
		corpses.append(body)
	if big:
		for i in 3:
			act("blast", e.x + (i - 1) * e.r * .8, e.y + (-12 if i % 2 else 10), {"r": 64.0 if e.type == 4 else 46.0, "delay": .1 + i * .11})
	# The camera leans in on the last enemy of a wave.
	var last := e.type == 4 or not boss and not spawn_left and portals.is_empty() and not foes.any(func(o: Foe) -> bool: return o != e and o.h > 0)
	if last and not first:
		finale = {"x": e.x, "y": e.y, "t": 0.0, "n": .17 if e.type == 4 else .12}
		finish_sound()
	chain(e)
	drop(e)
	kills += 1
	life_kills += 1
	mission("kills", 1)
	if e.type == 4:
		life_bosses += 1
		mission("bosses", 1)
		buzz(180)
	feats_check()
	add_score(100 * room)
	pay(10 if e.type == 4 else 2 if e.type == 3 else 1)
	if e.elite:
		life_elites += 1
		run_elites += 1
		mission("elites", 1)
		pay(2)
		add_score(100 * room)
		# A ring in the crown's colour bursts from where it fell.
		for k in [1.0, 1.7]:
			act("ring", e.x, e.y - e.r * .55, {"col": CROWN_INK[e.rank], "r": e.r * 2.4 * k, "delay": (k - 1) * .12})
		crowns.append({"x": e.x, "y": e.y - e.r, "vx": 70.0 if e.x < 210 else -70.0, "vy": -330.0, "t": 0.0, "rank": e.rank})
		chime([784, 1047, 1319], .045, .035)
	if e.gold:
		pay(GOLD_PRIZE)
		note("황금 딱딱이  +%d G" % GOLD_PRIZE)
		chime([988, 1318, 1568], .05, .03)
	if power() == 1 and kills % 20 == 0:
		_item(e, 1, keep(Pt.new(e.x, e.y), 16))


func bash(e: Foe, s: Seg) -> void:
	var angle := atan2(s.b.y - s.a.y, s.b.x - s.a.x)
	var damage := direct_damage(e, s)
	dash.hit[e] = true
	if e.type == 12 and e.twin and e.twin.h > 0:
		if not dash.hit.has(e.twin):
			e.blink = .13
			return
		harm(e.twin, e.twin.h, s.a, true)
	harm(e, damage, s.a, true)
	if e.h <= 0:
		_dash_kill(e)
	if levels[11] and e.type != 4 and not shield(e) and e.type != 13:
		var q := Pt.new(e.x, e.y)
		for i in 12:
			q.x += cos(angle) * 7
			q.y += sin(angle) * 7
			keep(q, 8)
			var other: Foe = null
			for o in foes:
				if o != e and o.h > 0 and span(o, q) < o.r + 14:
					other = o
					break
			if other:
				impact(q.x, q.y, 1, GOLD)
				harm(other, 1, q)
				break
		if e.h > 0:
			e.x = q.x
			e.y = q.y


## The bat earns a dash on its fourth hit. The dragon's first hit arcs to two more foes.
func hero_hit(e: Foe) -> void:
	if power() == 0 and dash.contacts == 4 and charges < slots():
		charges += 1
		charge_pulse = .16
		if charges == slots():
			refill = 0
		note("%s   돌진 +1" % CAST[hero][0], ICE)
		chime([659, 988], .05, .04)
	if power() == 3 and dash.contacts == 1:
		var close := foes.filter(func(o: Foe) -> bool: return o != e and o.h > 0 and span(o, e) < 170)
		close.sort_custom(func(a: Foe, b: Foe) -> bool: return span(a, e) < span(b, e))
		for o: Foe in close.slice(0, 2):
			add_fx("bolt", e.x, e.y).to = Pt.new(o.x, o.y)
			harm(o, 1, e)


func finish_dash() -> void:
	var d := dash
	var clean := foes.all(func(e: Foe) -> bool: return e.h <= 0) and portals.is_empty() and not spawn_left
	var bull := d.crossed.any(func(o: Shot) -> bool: return o.owner and d.hit.has(o.owner) and o.owner.h <= 0)
	var why := "연속 처치" if d.kos >= 3 else "반사 처치" if d.bank_kill else "탄막 돌파" if bull else "전멸" if clean and d.kos else ""
	if why:
		var bonus := 450 if daily_rule() == "trick" else 150
		prize = {"why": why, "until": time + 1.05, "n": bonus, "head": "완벽한 돌진"}
		add_score(bonus)
		if charges < slots():
			refill += delay() * (.35 if levels[13] else .18)
			if refill >= delay():
				gain(0)
		chime([784, 988, 1318], .045, .022)
	if levels[14]:
		var o := Fire.new()
		o.segs = d.history
		# What this dash already struck does not burn on the same pass.
		o.hit = d.hit.duplicate()
		fires.append(o)


## A dash kill sets off chain lightning and fireworks. What they knock out sets off nothing more.
func _dash_kill(e: Foe) -> void:
	if levels[16]:
		var r: float = POP_R[levels[16]]
		act("blast", e.x, e.y, {"r": r * .8})
		act("ring", e.x, e.y, {"col": "#ffb35c", "r": r})
		beep(150, 60, .2)
		for o in foes:
			if o != e and o.h > 0 and span(o, e) < r + o.r:
				harm(o, pop_damage(), e)
	if levels[15]:
		var from: Foe = e
		var done := {e: true}
		for j in levels[15]:
			var next: Foe = null
			for o in foes:
				if o.h > 0 and not done.has(o) and span(o, from) < ARC_REACH and (not next or span(o, from) < span(next, from)):
					next = o
			if not next:
				break
			done[next] = true
			add_fx("bolt", from.x, from.y).to = Pt.new(next.x, next.y)
			harm(next, base_damage(), from)
			from = next
		if done.size() > 1:
			chime([1319, 1760, 2093].slice(0, done.size() - 1), .03, .03)


func pop_damage() -> int:
	return levels[16] + rank / 12


func star_damage() -> int:
	return (levels[1] + 1) / 2


func mirror_damage() -> int:
	return 1 + levels[9]


## Homing stars one dash may send: the start and the wall bounces share this.
func star_cap() -> int:
	return 2 * levels[3]


## Split shards fly out from the first enemy a dash strikes.
func _split(e: Foe, seg: Seg) -> void:
	dash.split = true
	var a := atan2(seg.b.y - seg.a.y, seg.b.x - seg.a.x)
	for j in 2 * levels[17]:
		var turn: float = [.55, -.55, 1.1, -1.1][j]
		var o := _shot(Pt.new(e.x + cos(a + turn) * (e.r + 14), e.y + sin(a + turn) * (e.r + 14)), a + turn, 520)
		o.own = true
	act("ring", e.x, e.y, {"col": "#9fe6ff", "r": e.r * 2.2})
	chime([988, 1319], .03, .03)


# Enemy behaviour

func _in_swing(e: Foe, q: Pt) -> bool:
	var r := span(e, q)
	return r <= MELEE[e.type] and (q.x - e.x) * cos(e.angle) + (q.y - e.y) * sin(e.angle) >= r * .5


func _melee_step(e: Foe, moving: bool) -> void:
	var far: float = MELEE[e.type]
	if not e.swing:
		if e.t > .65:
			return
		if moving or span(e, p) > far:
			e.t = .66
			return
		e.swing = true
		cast_sound(e)
		e.angle = atan2(p.y - e.y, p.x - e.x)
	if e.t > 0:
		return
	if _in_swing(e, p):
		hurt(moving, foe_name(e) + "의 공격", e)
	e.pop = .2
	e.struck = time
	act("slash", e.x, e.y, {"a": e.angle, "r": far, "col": "#ff7a5c"})
	sample("metal_01" if e.type == 6 else "blade_01", .09, .85)
	# The drum monkey's cymbals send a ring out along the ground. Dash through it or stay out of reach.
	if e.type == 3:
		var q := Timed.new(e.x, e.y)
		q.t = far
		quakes.append(q)
		shake = maxf(shake, 4)
		sample("thud3", .16, .9)
	e.swing = false
	e.t = maxf(1.6, e.cd)


## The king loses his temper at half life. Two teeth join in and the slams begin once the warp is over.
func _enrage(e: Foe) -> void:
	e.rage = true
	rage_at = ui_time
	e.slam_wait = 2.2
	note("태엽 왕이 화났다!", RED)
	sample("creature_roar_01", .2, .8)
	shake = maxf(shake, 10)
	for i in 2:
		if portals.size() + foes.size() < 7:
			summon(1)


## The toy box spits out two teeth beside it, and from now on every bomb comes with a second one.
func _enrage_box(e: Foe) -> void:
	e.rage = true
	rage_at = ui_time
	note("장난감 상자가 화났다!", RED)
	sample("creature_roar_01", .2, .9)
	shake = maxf(shake, 10)
	var crowd := portals.size() + foes.filter(func(o: Foe) -> bool: return o.h > 0).size()
	for side in [-1, 1]:
		if crowd < 8:
			crowd += 1
			var q := Pt.new(e.x + side * 62, e.y + 44)
			keep(q, 10)
			_portal(1, q.x, q.y, .5)


## A ring marks where the player stood. Stay inside when it closes and it hurts.
## The king then stands dizzy with his shield down, open from every side.
func _step_slam(e: Foe, dt: float, moving: bool) -> void:
	if e.slam:
		e.slam.t -= dt
		if e.slam.t > 0:
			return
		var q := e.slam
		e.slam = null
		if span(p, q) <= SLAM_R:
			hurt(moving, "태엽 왕의 내려찍기", q)
		act("blast", q.x, q.y, {"r": SLAM_R, "col": "#ffb347"})
		e.pop = .2
		e.struck = time
		shake = maxf(shake, 9)
		sample("thud3", .3, .7)
		sample("metal_01", .14, .6)
		# A warp that started meanwhile goes first.
		if not e.leap and not e.warp:
			e.dazed = SLAM_DAZE
			e.turning = false
			# No volley warning while he is dizzy.
			e.t = maxf(e.t, .9)
		return
	if e.dazed > 0 or e.leap or e.warp or dash or e.h <= 0:
		return
	e.slam_wait -= dt
	if e.slam_wait > 0:
		return
	e.slam = Timed.new(p.x, p.y)
	e.slam.t = SLAM_TIME
	e.slam_wait = SLAM_EVERY
	# The volley waits until the dizzy spell is over.
	e.t = maxf(e.t, SLAM_TIME + .35)
	cast_sound(e)


## Half a turn takes 1.7 seconds in all, long enough to dash past and strike the back. Angry, about one.
## What the boss does next and how much of the wait is left, 1 to 0. Only for the picture.
func boss_next(e: Foe) -> Array:
	if e.dazed > 0:
		return ["빈틈!", clampf(e.dazed / SLAM_DAZE, 0, 1)]
	if e.leap or e.warp:
		return ["순간이동", 0.0]
	if e.slam:
		return ["내려찍기", 0.0]
	if e.guard:
		if e.rage and e.slam_wait < e.t:
			return ["내려찍기", clampf(e.slam_wait / SLAM_EVERY, 0, 1)]
		return ["탄환", clampf(e.t / maxf(e.cd, .9), 0, 1)]
	if e.bomb:
		return ["폭탄 둘" if e.rage else "폭탄", clampf(e.t / 2.25, 0, 1)]
	return ["탄환", clampf(e.t / 2.25, 0, 1)]


func _swing_guard(e: Foe, dt: float) -> void:
	if not e.turning:
		return
	e.turn_wait -= dt
	if e.turn_wait > 0:
		return
	var gap := atan2(sin(e.turn - e.angle), cos(e.turn - e.angle))
	var step := GUARD_SPEED * (1.7 if e.rage else 1.0) * dt
	if absf(gap) <= step:
		e.angle = e.turn
		e.turning = false
	else:
		e.angle += signf(gap) * step


## Walk during the safe part of the attack cycle. Never rotate a shield to follow a drift.
func _patrol(e: Foe, dt: float) -> void:
	var k := e.type
	var wait := .65 if MELEE[k] else .58 if k == 2 or e.guard else .9
	if e.dazed > 0 or e.t <= wait or e.aim or e.rush or e.rounds or e.blink > 0:
		return
	var dx := p.x - e.x
	var dy := p.y - e.y
	var r := hypot(dx, dy)
	if not r:
		r = 1
	var forward: float = APPROACH[k] if r > 62 else 0
	var side: float = e.side * STRAFE[k] * cos(e.stride * 1.65)
	var x := e.x
	var y := e.y
	var raw := dt
	dt *= pace()
	if e.rank == 1:
		dt *= FAST_ELITE
	e.x += dt * (side if k == 12 else (dx * forward - dy * side) / r)
	e.y += dt * (0.0 if k == 12 else (dy * forward + dx * side) / r)
	keep(e, 53 if e.guard else 42 if k == 6 else 0)
	# A fast elite kicks up dust every few steps, so its speed reads at a glance.
	if e.rank == 1 and floorf(clock * 5) != floorf((clock - raw) * 5) and hypot(e.x - x, e.y - y) > .2:
		act("dust", e.x - (e.x - x) / hypot(e.x - x, e.y - y) * e.r * .6, e.y + e.r * .35)
	if k == 12 and e.twin:
		var twin := e.twin
		if twin.leader or twin.blink > 0 or twin.t <= .9 or twin.aim:
			e.x = x
			e.y = y
			return
		var goal := twin.x + (e.x - x)
		var ox := twin.x
		var oy := twin.y
		twin.x = goal
		keep(twin)
		if absf(twin.x - goal) + absf(twin.y - oy) > .00001:
			twin.x = ox
			twin.y = oy
			e.x = x
			e.y = y
		twin.stride = e.stride + dt
	e.stride += dt


func _spread(e: Foe) -> void:
	var n := 2 if e.type == 4 else 1
	for j in range(-n, n + 1):
		_shot(e, e.angle + j * .27, 207, e)


## The body snaps forward and the shot leaves with a flash.
func _release(e: Foe, quiet := false) -> void:
	e.pop = .2
	e.struck = time
	if quiet:
		return
	if e.guard:
		act("ring", e.x, e.y, {"r": e.r + 26, "col": "#ffcf6a"})
	else:
		act("muzzle", e.x + cos(e.angle) * (e.r + 4), e.y + sin(e.angle) * (e.r + 4), {"a": e.angle, "col": cast_colour(e), "size": 1.5 if e.type == 4 or e.mini else 1.0})


## The boss folds away, marks its landing spot, then slams in.
func _step_warp(e: Foe, dt: float) -> void:
	if not e.leap:
		e.leap = Timed.new(78 if e.x > 210 else 342, 216 if e.y > 385 else 540)
		keep(e.leap, 53)
		e.leap.t = WARP_TIME
		e.warp = false
		e.turning = false
		e.swing = false
		warp_sound(false)
		return
	e.leap.t -= dt
	if e.leap.t > 0:
		return
	act("warpOut", e.x, e.y)
	e.x = e.leap.x
	e.y = e.leap.y
	e.leap = null
	e.enter = .22
	e.angle = atan2(p.y - e.y, p.x - e.x)
	e.fan = e.angle
	e.fan_set = true
	e.t = .96
	act("warpIn", e.x, e.y)
	shake = maxf(shake, 7)
	warp_sound(true)
	# Nobody gets trapped under it. This shove does no damage.
	if span(p, e) < e.r + 34:
		push(atan2(p.y - e.y, p.x - e.x) if span(p, e) > 1 else PI / 2, 620)


func _aim_rush(e: Foe) -> void:
	var dx := cos(e.angle)
	var dy := sin(e.angle)
	var far := minf(360, minf(INF if absf(dx) < .0001 else ((375 if dx > 0 else 45) - e.x) / dx, INF if absf(dy) < .0001 else ((658 if dy > 0 else 140) - e.y) / dy))
	for w in edges:
		var dot := dx * w.nx + dy * w.ny
		if dot < 0:
			far = minf(far, maxf(0, inset(e, w) / -dot))
	for r in rocks:
		var h := ray_rock(r, e, dx, dy)
		if h.size():
			far = minf(far, h[0])
	far = maxf(0, far)
	e.aim.x = e.x + far * dx
	e.aim.y = e.y + far * dy
	e.aim.dx = dx
	e.aim.dy = dy
	e.aim.left = far


func _special_step(e: Foe, dt: float, moving: bool) -> void:
	var k := e.type
	if e.dazed > 0:
		e.dazed -= dt
		return
	if e.rush:
		if moving:
			return
		var u := e.rush
		var d := minf(u.left, dt * 690)
		var x := e.x + u.dx * d
		var y := e.y + u.dy * d
		e.x = x
		e.y = y
		keep(e)
		# It may have walked since it aimed, so a wall ends the charge early.
		u.left = u.left - d if hypot(e.x - x, e.y - y) < 1 else 0.0
		if floorf((u.left + d) / 22) != floorf(u.left / 22):
			act("dust", e.x - u.dx * e.r * .7, e.y - u.dy * e.r * .7)
		if span(e, p) < e.r + 13:
			hurt(moving, foe_name(e) + "의 돌진", e)
		if u.left <= 0:
			e.rush = null
			e.struck = time - .2
			e.t = e.cd
			# A big train, or a hurt one, runs twice and then stands dazed.
			if e.mini or e.h * 2 <= e.full:
				e.second = not e.second
				if e.second:
					e.t = .9
				else:
					e.dazed = 1.5
					e.t += e.dazed
					shake = 6
					sample("metal_01", .16, .72)
			impact(e.x, e.y, 1, KINDS[k][1])
		return
	if e.rounds:
		if e.t <= 0:
			if e.mini:
				_spread(e)
			else:
				_shot(e, e.angle, 305, e)
			_release(e)
			beep(310, 160, .07, .016)
			e.rounds -= 1
			e.t = .115 if e.rounds else e.cd
		return
	if not e.aim and e.t <= .9:
		e.aim = Aim.new(p.x, p.y)
		cast_sound(e)
		e.angle = atan2(p.y - e.y, p.x - e.x)
		if k == 5:
			_aim_rush(e)
		# The angry toy box drops a second bomb beside the first, so stepping sideways is not enough.
		if k == 4 and e.bomb and e.rage:
			var far := maxf(1, span(p, e))
			for side in [1 if e.h % 2 else -1, -1 if e.h % 2 else 1]:
				e.echo = Pt.new(p.x - (p.y - e.y) / far * 120 * side, p.y + (p.x - e.x) / far * 120 * side)
				keep(e.echo, 20)
				if span(e.echo, p) > 90:
					break
	if e.t > 0:
		return
	var target := e.aim
	e.aim = null
	e.t = e.cd
	_release(e, k == 5 or k == 7 or k == 8 or k == 4 and e.bomb)
	if k >= 10:
		_shot(e, e.angle, 157, e)
	if k == 5:
		e.rush = target
	if k == 4 and not e.bomb:
		_spread(e)
	if k == 7 or k == 4 and e.bomb:
		if span(p, target) <= 82:
			hurt(moving, foe_name(e) + "의 폭발", target)
		act("blast", target.x, target.y, {"r": 82.0, "col": "#a66bf0" if k == 4 else "#ff8a3c"})
		shake = maxf(shake, 6)
		# The frog's landing hurts its friends too, so luring it over a crowd pays.
		if k == 7:
			for o in foes:
				if o != e and o.h > 0 and o.type != 4 and span(o, target) <= 82 + o.r * .5:
					harm(o, 1, target)
		if k == 4 and e.echo:
			if span(p, e.echo) <= 82:
				hurt(moving, foe_name(e) + "의 폭발", e.echo)
			act("blast", e.echo.x, e.echo.y, {"r": 82.0, "col": "#a66bf0"})
			e.echo = null
	if k == 8:
		var o := Pool.new(target.x, target.y)
		o.t = 4.2
		pools.append(o)
		act("splash", target.x, target.y)
	if k == 4:
		e.bomb = not e.bomb
		e.t = 1.75 if e.h <= e.full / 2.0 else 2.25
	if k == 9:
		if e.mini:
			_spread(e)
			e.rounds = 1
			e.t = .42
		else:
			_shot(e, e.angle, 305, e)
			e.rounds = 4
			e.t = .115
	beep(230, 100, .14, .025)


func _field_step(dt: float, moving: bool) -> void:
	for o in pools:
		o.t -= dt
		if span(o, p) > 58 or moving or phase > 0:
			o.tick = 0
			continue
		o.tick += dt
		if o.tick >= .6:
			hurt(moving, "고무 악어의 물웅덩이", o, true)
			o.tick = 0
	pools = pools.filter(func(o: Pool) -> bool: return o.t > 0)
	for q in quakes:
		var was := q.t
		q.t += QUAKE_SPEED * dt
		var d := span(q, p)
		if d > was - QUAKE_BAND and d < q.t + QUAKE_BAND and d <= QUAKE_REACH + QUAKE_BAND:
			hurt(moving, "북치는 원숭이의 충격파", q)
	quakes = quakes.filter(func(q: Timed) -> bool: return q.t < QUAKE_REACH)


# Walls that rise mid-fight, fire, and the twin dash

func clear_barrier() -> void:
	if barrier and barrier.up:
		rocks = rocks.filter(func(r: Rock) -> bool: return not r.barrier)
	barrier = null
	wall_delay = 3


func _wall_space(parts: Array[Rock]) -> bool:
	for r in parts:
		var s := rock_size(r)
		if span(r, p) <= s + 22:
			return false
		for w in edges:
			if inset(r, w) <= s + 24:
				return false
		for o in rocks:
			if span(o, r) < rock_size(o) + s + 20:
				return false
		for o in gates:
			if span(o, r) < o.r + s + 20:
				return false
		for e in foes:
			if e.h > 0 and span(e, r) < e.r + s + 5:
				return false
		for o in portals:
			if span(o, r) < s + 35:
				return false
	return true


func _step_barrier(dt: float) -> void:
	if dash or ghost or mode != "play":
		return
	if barrier:
		if barrier.owner.h <= 0:
			clear_barrier()
			return
		barrier.t -= dt
		if barrier.t > 0:
			return
		if barrier.up or not _wall_space(barrier.parts) or foes.any(func(e: Foe) -> bool: return e.type == 5 and (e.aim or e.rush)):
			clear_barrier()
			return
		rocks.append_array(barrier.parts)
		barrier.up = true
		barrier.t = 3
		sample("thud3", .21, .65)
		return
	var owner: Foe = null
	for e in foes:
		if e.h > 0 and (e.type == 4 and not e.guard or room >= 11 and e.type == 10):
			owner = e
			break
	if not owner:
		return
	wall_delay -= dt
	if wall_delay > 0:
		return
	for i in 3:
		var y: float = [400, 250, 550][wall_row % 3]
		wall_row += 1
		var parts: Array[Rock] = []
		for x in [170, 210, 250]:
			var o := _rock(x, y, 12, 12, 12)
			o.barrier = true
			parts.append(o)
		if not _wall_space(parts):
			continue
		barrier = Barrier.new()
		barrier.owner = owner
		barrier.parts = parts
		return
	wall_delay = .5


func _step_puzzles(dt: float) -> void:
	_step_barrier(dt)
	for trail in fires:
		trail.t -= dt
		if trail.t <= 0:
			continue
		for e in foes:
			# One burn at a time: overlapping paths do not stack on the same enemy.
			if e.h <= 0 or trail.hit.has(e) or time - e.burnt < FIRE_GAP:
				continue
			for s in trail.segs:
				if s.foe == e and s.kind == "enemy" or near(e, s.a, s.b, s.d) < e.r + 5:
					trail.hit[e] = true
					e.burnt = time
					harm(e, 1, s.a)
					break
	fires = fires.filter(func(o: Fire) -> bool: return o.t > 0)
	if ghost:
		_step_clone(dt)


func clone_path() -> Array[Seg]:
	return path(pull(25 * PI / 180) if levels[8] else null, p, false, 2)


func _step_of(x: float, y: float, left: float, warped: bool, ric := false, banks := 0) -> Step:
	var o := Step.new()
	o.x = x
	o.y = y
	o.left = left
	o.warped = warped
	o.ric = ric
	o.banks = banks
	return o


func _step_clone(dt: float) -> void:
	var g := ghost
	var move := dt * 1480
	while g.seg and move > 0:
		var s := g.seg
		if s.foe and s.foe.h <= 0:
			var again := path(_step_of(s.b.x - s.a.x, s.b.y - s.a.y, s.energy - g.pos, g.warped), g)
			g.seg = again[0] if again.size() else null
			g.pos = 0
			continue
		var n := minf(s.d - g.pos, move)
		g.pos += n
		move -= n
		g.x = s.a.x + (s.b.x - s.a.x) * g.pos / s.d
		g.y = s.a.y + (s.b.y - s.a.y) * g.pos / s.d
		if g.pos < s.d - .0001:
			return
		if s.kind == "enemy" and not g.hit.has(s.foe):
			g.hit[s.foe] = true
			harm(s.foe, 1, s.a)
		if s.exit:
			g.x = s.exit.x
			g.y = s.exit.y
			g.warped = true
		g.pos = 0
		g.seg = null
		if s.next:
			g.steps += 1
			if g.steps < 18:
				var more := path(s.next, g)
				if more.size():
					g.seg = more[0]
	if not g.seg:
		ghost = null


# One small step of the fight

func update(dt: float) -> void:
	if not mode in ["play", "rest"] or first or drag:
		return
	if stun > 0:
		stun -= dt
		return
	tick_chain(dt)
	hp_time = maxf(0, hp_time - dt)
	gain(dt)
	time += dt
	if mode == "play":
		spawns(dt)
	inv -= dt
	flash -= dt
	shake = maxf(0, shake - dt * 28)
	var calm := exp(-dt * 24)
	punch_x *= calm
	punch_y *= calm
	zoom *= exp(-dt * 11)
	step_acts(dt)
	hero_flash -= dt
	if shove.size():
		if not dash:
			p.x += shove.x * dt
			p.y += shove.y * dt
			keep(p)
		var k := exp(-dt * 15)
		shove.x *= k
		shove.y *= k
		if not dash:
			shove.t -= dt
		if dash or shove.t <= 0:
			shove = {}
	for o in fx:
		o.t -= dt
		o.x += o.vx * dt
		o.y += o.vy * dt
	fx = fx.filter(func(o: Fx) -> bool: return o.t > 0)
	pulls = pulls.filter(func(o: Pull) -> bool: return time - o.start < o.span)
	for o in trail:
		o.t -= dt
	trail = trail.filter(func(o: Trail) -> bool: return o.t > 0)
	var moving := dash != null
	_step_puzzles(dt)
	step_morph(dt)
	if dash:
		_step_dash(dt)
	foes = foes.filter(func(e: Foe) -> bool: return e.h > 0)
	for e in foes:
		_step_foe(e, dt, moving)
		if not hp:
			return
	_field_step(dt, moving)
	if not hp:
		return
	_step_shots(dt, moving)
	if not hp:
		return
	foes = foes.filter(func(e: Foe) -> bool: return e.h > 0)
	if mode == "play" and not dash:
		var over := foes.is_empty() and portals.is_empty() and not spawn_left
		if boss:
			over = not foes.any(func(e: Foe) -> bool: return e.type == 4) and not portals.any(func(o: Portal) -> bool: return o.type == 4)
		if over:
			foes = []
			drag = null
			rest_now()
	if not dash and gems.any(func(g: Gem) -> bool: return time - g.at >= g.span and span(g, p) <= width() + 11):
		collect()
	if chest_due and not dash and not drag and mode == "rest":
		open_chest()
	if stock and not dash:
		choose()


func _step_dash(dt: float) -> void:
	# Guided projectiles can remove a target before arrival.
	var target := dash.path[0]
	if target.foe and target.foe.h <= 0:
		var again := path(_step_of((target.b.x - target.a.x) / target.d, (target.b.y - target.a.y) / target.d, target.energy - dash.pos,
			dash.history.any(func(s: Seg) -> bool: return s.exit != null), target.ric, target.banks), p)
		if again.size():
			if dash.pos > 0:
				var done := Seg.new()
				done.a = target.a
				done.b = Pt.new(p.x, p.y)
				done.d = dash.pos
				done.kind = target.kind
				done.foe = target.foe
				dash.history.append(done)
			dash.path = again
			dash.pos = 0
	var remaining := dash.path[0].energy - dash.pos
	var speed := sqrt(3100 * remaining)
	var step := remaining if speed <= 1550 * dt else dt * (speed - 775 * dt)
	while step > 0 and dash.path.size():
		var seg := dash.path[0]
		var d := minf(step, seg.d - dash.pos)
		step -= d
		dash.pos += d
		var from := Trail.new(p.x, p.y)
		from.index = dash.steps
		dash.steps += 1
		p.x = seg.a.x + (seg.b.x - seg.a.x) * dash.pos / seg.d
		p.y = seg.a.y + (seg.b.y - seg.a.y) * dash.pos / seg.d
		trail.append(from)
		collect(from if d > 0 else null, d)
		if dash.pos < seg.d - .00001:
			continue
		dash.path.pop_front()
		dash.pos = 0
		dash.history.append(seg)
		if seg.kind == "enemy":
			if seg.foe.h > 0:
				_contact(seg)
		elif seg.bounced or seg.exit:
			_bounce(seg)
		if seg.next and dash.history.size() < 18:
			dash.path = path(seg.next, p)
		step = 0
	if dash.path.is_empty():
		_land()


func _contact(seg: Seg) -> void:
	var e := seg.foe
	dash.contacts += 1
	bash(e, seg)
	hero_hit(e)
	if levels[17] and not dash.split:
		_split(e, seg)
	var dead := e.h <= 0
	bump(e.x + seg.nx * e.r, e.y + seg.ny * e.r, seg.nx, seg.ny, dash.contacts, "kill" if dead else "enemy")
	# A pinned rattle must never stack hit stops.
	if not seg.pinned:
		stun = maxf(stun, (.066 if dead else .036) + mini(4, dash.contacts) * .004)
	act("cut", e.x, e.y, {"a": atan2(seg.b.y - seg.a.y, seg.b.x - seg.a.x), "n": dash.contacts, "dead": dead})
	zoom = maxf(zoom, (.026 if dead else .014) + .003 * mini(5, dash.contacts))
	kick((seg.b.x - seg.a.x) / seg.d, (seg.b.y - seg.a.y) / seg.d, 9 if dead else 5)
	haptic(18 if dead else 10)
	dash.ric = true


func _bounce(seg: Seg) -> void:
	dash.ric = true
	if seg.kind == "shield":
		shake = 4
		# Shield break: the blow goes through the shield it bounced off.
		if levels[19] and seg.foe.h > 0:
			breaking = true
			harm(seg.foe, levels[19], Pt.new(p.x, p.y))
			breaking = false
			act("ring", seg.foe.x, seg.foe.y, {"col": "#ffd15c", "r": seg.foe.r * 2.4})
		if not seg.pinned:
			stun = .043
		if seg.foe.type == 13:
			seg.foe.dizzy = true
			seg.foe.type = 1
			seg.foe.swing = false
			seg.foe.t = 1.8
			seg.foe.cd = 2
			dash.hit[seg.foe] = true
	elif seg.exit:
		chime([587, 880], .04, .03)
	if seg.exit:
		impact(p.x, p.y, 2, ICE)
		p.x = seg.exit.x
		p.y = seg.exit.y
		impact(p.x, p.y, 2, ICE)
	else:
		bump(p.x - seg.nx * 18, p.y - seg.ny * 18, seg.nx, seg.ny, dash.contacts + 1, "shield" if seg.kind == "shield" else "wall")
		kick(-seg.nx, -seg.ny, 3)
		haptic(7)
	if levels[3] and seg.wall:
		shoot(ceili(levels[3] / 2.0), true)
	if power() == 6 and seg.wall and not dash.fired:
		dash.fired = true
		shoot(1)


func _land() -> void:
	# The dinosaur lands with a stomp after any dash that struck someone.
	if power() == 4 and dash.contacts:
		shake = maxf(shake, 7)
		beep(120, 40, .25)
		for e in foes:
			if e.h > 0 and span(p, e) < STOMP_R + e.r:
				harm(e, 1, p)
		var thump := add_fx("ring", p.x, p.y)
		thump.col = "#9fe36b"
		thump.r = STOMP_R
	if levels[1]:
		impact(p.x, p.y, levels[1], GOLD)
		beep(170, 50, .23)
		for e in foes:
			if span(p, e) < area() + e.r:
				harm(e, star_damage(), p)
		var wave := add_fx("ring", p.x, p.y)
		wave.col = GOLD
		wave.r = area()
	collect()
	finish_dash()
	if dash.crowned >= 2:
		life_sweeps += 1
		feats_check()
		pay(CROWN_SWEEP * dash.crowned)
		note("왕관 %d개 쓸어 담기  +%d G" % [dash.crowned, CROWN_SWEEP * dash.crowned], GOLD, "", 1.4)
		chime([784, 988, 1175, 1568], .05, .04)
		buzz(40)
	var n := dash.contacts
	if n > 1:
		pierce_sound(n)
		var had := score
		# Worth as much as a kill on the same wave for every contact after the first.
		add_score(100 * room * (n - 1))
		save()
		pierce = {"n": n, "gain": score - had, "left": .9}
	if levels[10]:
		phase = .2 + .15 * levels[10]
	if levels[21] and dash.kos >= REAP_KILLS[levels[21]]:
		act("ring", p.x, p.y - 30, {"col": "#ff8fa8", "r": 70.0})
		if hp < cap:
			hp += 1
			hp_time = 2
			note("생명 수확  ♥ +1", "#ff8079")
		else:
			add_score(50 * room)
		chime([784, 1047], .05, .04)
	sprite_effect(p.x, p.y + 12, 0, 72)
	land = {"x": p.x, "y": p.y, "t": time, "count": n}
	dash = null


func _step_foe(e: Foe, dt: float, moving: bool) -> void:
	if e.volley:
		e.volley.t -= dt
		if e.volley.t <= 0:
			for j in 12:
				_shot(e.volley, TAU * j / 12, 165, e)
			act("ring", e.volley.x, e.volley.y, {"r": 46.0, "col": "#ff7a5c"})
			e.volley = null
	e.blink -= dt
	if e.pop > 0:
		e.pop -= dt
	if e.enter > 0:
		e.enter -= dt
	if e.gold:
		_step_gold(e, dt, moving)
		return
	if e.rage and e.guard:
		_step_slam(e, dt, moving)
		if e.dazed > 0:
			e.dazed -= dt
			return
	if e.leap or e.warp and not dash:
		if not dash:
			_step_warp(e, dt)
		return
	e.t -= dt
	if not moving:
		_patrol(e, dt)
	if MELEE[e.type]:
		_melee_step(e, moving)
		return
	if e.type != 2 and not e.guard:
		_special_step(e, dt, moving)
		return
	var a := atan2(p.y - e.y, p.x - e.x)
	if not moving and e.t > .58 and not e.guard:
		e.angle = a
	if e.guard and not moving:
		_swing_guard(e, dt)
	if e.t > 0:
		return
	var fan := (10 if e.h <= e.full / 2.0 else 7) if e.guard else 3
	for j in fan:
		var angle := (e.fan if e.fan_set else e.angle) + TAU * j / fan if e.guard else e.angle + (j - (fan - 1) / 2.0) * .29
		_shot(e, angle, 138 + mini(90, room * 4), e)
	# Each volley marks where the player stood. The shield swings there late and slowly.
	if e.guard and not dash:
		e.turning = true
		e.turn = a
		e.turn_wait = GUARD_WAIT * (.5 if e.rage else 1.0)
		e.fan = a
		e.fan_set = true
	e.t = e.cd * .72 if e.type == 4 and e.h <= e.full / 2.0 else e.cd
	_release(e)
	beep(260, 145, .16, .017)


func _step_shots(dt: float, moving: bool) -> void:
	for o in shots:
		if o.magic:
			if o.target and o.target.h <= 0:
				o.target = null
				for f in foes:
					if f.h > 0:
						o.target = f
						break
			if not o.target:
				o.dead = true
				continue
			var a := atan2(o.target.y - o.y, o.target.x - o.x)
			o.vx = .65 * o.vx + 174 * cos(a)
			o.vy = .65 * o.vy + 174 * sin(a)
		o.x += o.vx * dt
		o.y += o.vy * dt
		if o.own:
			for e in foes:
				if e.h > 0 and span(o, e) < e.r + 8:
					o.dead = true
					harm(e, 1 if o.magic else mirror_damage(), Pt.new(o.x - o.vx * dt, o.y - o.vy * dt))
					impact(o.x, o.y, 2, GOLD)
					break
			continue
		if span(o, p) >= 18:
			continue
		if moving:
			if dash:
				dash.crossed.append(o)
			if levels[9]:
				reflect(o)
			else:
				o.dead = true
				particles(o.x, o.y, ICE, 6)
				add_score(10)
		elif phase <= 0 and inv <= 0:
			o.dead = true
			hurt(moving, foe_name(o.owner) + "의 탄환", o.owner if o.owner.h > 0 else o, false, atan2(o.vy, o.vx))
			if not hp:
				return
	shots = shots.filter(func(o: Shot) -> bool:
		return not o.dead and o.x > 18 and o.x < 402 and o.y > 106 and o.y < 694 \
			and edges.all(func(w: Edge) -> bool: return inset(o, w) >= -14) \
			and not rocks.any(func(r: Rock) -> bool: return rock_gap(o, r) < -10))


# Touch

func inside(a: Pt, b: Hit) -> bool:
	return a.x >= b.x and a.x < b.x + b.w and a.y >= b.y and a.y < b.y + b.h


func touch_down(id: int, at: Pt) -> void:
	if drag or pressed.size():
		return
	for b in buttons:
		if inside(at, b):
			pressed = {"id": id, "b": b, "in": true, "mode": mode, "t": ui_time}
			ui_press(b.kind, b.row)
			return
	if not mode in ["play", "rest"] or dash:
		return
	if not charges:
		if locked <= 0:
			beep(170, 110, .1)
		locked = .24
		return
	drag = Drag.new()
	drag.a = at
	drag.b = at
	drag.id = id
	drag.t = ui_time
	drag.trace = [[at, now_ms.call()]]
	beep(520, 370, .1, .025)


func touch_move(id: int, at: Pt) -> void:
	if pressed.size() and pressed.id == id:
		pressed.in = inside(at, pressed.b)
	if not drag or drag.id != id:
		return
	drag.b = at
	# Each quarter of the pull clicks a little higher, so power is felt as well as seen.
	var step := int(4 * minf(1, span(drag.a, drag.b) / 100) + .001)
	if step > drag.step:
		pluck(440 + step * 120, .07, .03 if step == 4 else .018, "triangle", 0, 520 + step * 130)
		if step == 4:
			pluck(1320, .12, .014, "sine")
		haptic(14 if step == 4 else 5)
	drag.step = step
	var ms: float = now_ms.call()
	drag.trace.append([at, ms])
	while drag.trace.size() > 2 and ms - drag.trace[0][1] > 160:
		drag.trace.pop_front()


## A finger lifting off rolls a few pixels. Keep the aim the player held just before.
func _steady() -> void:
	var ms: float = now_ms.call()
	for i in range(drag.trace.size() - 1, -1, -1):
		if ms - drag.trace[i][1] >= 45:
			var held: Pt = drag.trace[i][0]
			if span(held, drag.b) < 14 and span(held, drag.a) >= 20:
				drag.b = held
			return


func touch_up(id: int, at: Pt) -> void:
	if pressed.size() and pressed.id == id:
		var b: Hit = pressed.b
		var ok: bool = pressed.mode == mode and inside(at, b)
		pressed = {}
		if ok:
			ripple = {"x": at.x, "y": at.y, "t": ui_time, "mode": mode, "x0": b.x, "y0": b.y}
			buttons = []
			b.go.call()
		ui_release(b.kind, ok)
		return
	if not drag or drag.id != id:
		return
	drag.b = at
	_steady()
	var route := path(pull(), p, false, 2)
	var copy := clone_path()
	drag = null
	if route.is_empty():
		return
	if copy.size():
		ghost = Clone.new(p.x, p.y)
		ghost.seg = copy[0]
	first = false
	shove = {}
	charges -= 1
	burst = 0
	dash = Dash.new()
	dash.path = [route[0]]
	swipes += 1
	shoot()
	beep(610, 90, .15, .052)
	var s := route[0]
	launch((s.b.x - s.a.x) / s.d, (s.b.y - s.a.y) / s.d)
	kick(-(s.b.x - s.a.x) / s.d, -(s.b.y - s.a.y) / s.d, 3)
	haptic(12)


func touch_cancel(id: int) -> void:
	if pressed.size() and pressed.id == id:
		pressed = {}
	if drag and drag.id == id:
		drag = null


func pause() -> void:
	pressed = {}
	buttons = []
	drag = null
	if mode == "play" or mode == "rest":
		resume_to = mode
		mode = "pause"
		score_gate.to(0, .05)
