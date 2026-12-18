extends "res://src/combat.gd"
## Menus and the screens around a run. The fight itself is drawn in main.gd.

const TITLE := ["튕겨라", "탐험대"]
const GEAR_PRICE := {"dash": 30, "aug": 15, "skip": 40, "gold": 20, "score": 20}
const GEAR_ITEMS := [["dash", "돌진 +1"], ["skip", "웨이브 5부터 시작"], ["gold", "골드 +50%"], ["score", "점수 +30%"]]
const GEAR_SKIP_WAVE := 5
const GEAR_RED := "#ff9a8f"
## Panel colour is the level a pick reaches. The last one is always the final level.
const TIERS := ["#6fe0b4", "#74b8ff", "#c39bff", "#ff9d7a", "#ffd15c"]
const BOARD_ROWS := 8
const AUG_LINES := {
	0: "벽에 튕겨도 속도가 덜 줄어요", 1: "착지하면 주변 적에게 폭발 피해", 2: "몸이 커져 더 넓게 부딪혀요", 3: "돌진 시작과 벽 반사 때 유도탄 발사",
	5: "거리는 짧아지지만 더 세게 쳐요", 7: "돌진을 더 많이, 더 빨리 채워요", 8: "비스듬한 방향으로 분신도 돌진해요", 9: "돌진에 닿은 탄환을 적에게 되돌려요",
	10: "착지 직후 잠깐 공격을 받지 않아요", 11: "맞은 적이 밀려나 옆 적을 들이받아요", 12: "적의 등 뒤를 치면 피해가 늘어요", 13: "3명 처치나 반사 처치 때 충전이 더 차요",
	14: "지나간 길이 불타 적에게 피해", 15: "돌진으로 처치하면 번개가 옆 적에게 튀어요", 16: "돌진으로 처치한 적이 펑 터져요",
	17: "처음 맞힌 적에서 작은 조각이 갈라져 날아가요", 18: "하트 한 칸 대신 골드와 점수가 늘어요", 19: "방패에 튕겨도 피해를 주고 껍질을 뚫어요",
	20: "콤보 5마다 돌진 피해 +1", 21: "한 번에 여럿 처치하면 하트 1칸 회복"}
## Card colours for augments added after the art sheet's colour list.
const NEW_INK := ["#a8d8ff", "#ffb35c", "#9fe6ff", "#ffd15c", "#ffc98a", "#ff93ad", "#ff8fa8"]

var gear_picks := {}
var gear_note := ""
var gear_spin := -1.0
var revive_seen := -1.0
var revive_at := 0.0
var shop_from := "home"
var buying := -1
var toast := ""
var confirm_at := 0.0
var board_from := "home"
var name_box: CanvasLayer
## 0 shows all-time runs, a day number shows that day's challenge runs.
var board_day := 0
## 0 characters, 1 trail looks.
var shop_tab := 0
var trail_buying := -1


# Pieces

func button(x: float, y: float, w: float, h: float, go: Callable, kind := "normal", row := 0) -> void:
	var b := Hit.new()
	b.x = x
	b.y = y
	b.w = w
	b.h = h
	b.go = go
	b.kind = kind
	b.row = row
	buttons.append(b)


## Starts a pressable panel. The caller draws it, then calls pen.restore().
func down(x: float, y: float, w: float, h: float) -> bool:
	var held: bool = pressed.size() > 0 and pressed.b.x == x and pressed.b.y == y and pressed.in
	pen.save()
	if held:
		var u := clampf((ui_time - pressed.t) / .11, 0, 1)
		var s := .972 - .017 * sin(PI * u)
		pen.translate(x + w / 2, y + h / 2 + 4)
		pen.scale(s, s)
		pen.translate(-x - w / 2, -y - h / 2)
	elif ripple.size() and ripple.mode == mode and ripple.x0 == x and ripple.y0 == y:
		var r: float = (ui_time - ripple.t) / .2
		if r < 1:
			var s := 1 + .018 * sin(r * PI) * exp(-r)
			pen.translate(x + w / 2, y + h / 2)
			pen.scale(s, s)
			pen.translate(-x - w / 2, -y - h / 2)
	return held


func pill(x: float, y: float, w: float, h: float, label: String, go: Callable, lit := true, kind := "normal") -> void:
	var held := down(x, y, w, h)
	if ui_skin == "toy":
		# A rendered toy button that sinks a little while pressed.
		var sink := 3.0 if held else 0.0
		kit_bar("pill_gold" if lit else "pill_green", x - 4, y - 2 + sink, w + 8, h + 10 - sink, Color(.92, .92, .92) if held else Color.WHITE)
		pen.text(label, x + w / 2, y + h / 2 - 2 + sink, (28 if h > 70 else 21) if lit else 18, "#4a2a08" if lit else WHITE)
	else:
		pen.box(x, y, w, h, 12, ("#edac54" if held else "#ffcb70") if lit else "#41675b" if held else "#294940")
		pen.text(label, x + w / 2, y + h / 2, (28 if h > 70 else 21) if lit else 18, "#26221c" if lit else WHITE)
	pen.restore()
	button(x, y, w, h, go, kind)


## Text that shrinks to fit a width.
func fit(t: String, x: float, y: float, n: float, w: float, color: Variant, align := "left") -> void:
	if t:
		pen.text(t, x, y, minf(n, n * w / pen.measure(t, n)), color, align)


func curtain() -> void:
	pen.fade_rect(0, 0, W, H, "#204438", "#0b201e")


func not_stored(y: float, n := 14.0) -> void:
	if not stored:
		pen.text("창을 닫으면 기록이 사라져요", W / 2, y, n, RED)


func menu_back(dim: bool) -> void:
	draw_map(0)
	pen.fade_rect(0, 0, W, 300, "#0b2420e0", "#0b242000")
	pen.fade_rect(0, 520, W, 300, "#0b242000", "#0b2420f2")
	if dim:
		pen.rect(0, 0, W, H, "#0a1d1bb8")


func _switch(x: float, id: String, on: bool, go: Callable) -> void:
	var held := down(x, 16, 46, 46)
	panel_box(x, 16, 46, 46, 14, "#ffffff3d" if held else "#0d1f2399", "#ffffff38", 1.5)
	pen.save()
	pen.translate(x + 23, 39)
	pen.scale(.66, .66)
	pen.alpha = 1.0 if on else .38
	icon(id, 0, 0, CREAM)
	pen.restore()
	if not on:
		pen.line(x + 12, 50, x + 34, 28, CREAM, 3)
	pen.restore()
	button(x, 16, 46, 46, go)


func sound_switches() -> void:
	_switch(306, "sound", sound, toggle_sound)
	_switch(358, "music", music, toggle_music)


func coin_text(x: float, y: float) -> void:
	pen.save()
	pen.translate(x + 13, y)
	pen.scale(.6, .6)
	icon("gold", 0, 0, GOLD)
	pen.restore()
	pen.text(str(bank), x + 32, y + 1, 20, GOLD, "left")


# Home and departure

func home_ui() -> void:
	menu_back(false)
	coin_text(18, 39)
	sound_switches()
	for i in TITLE.size():
		pen.text(TITLE[i], 210, 112 + 68 * i, 66, WHITE)
	if best:
		pen.text("최고 웨이브 %d     최고 점수 %d" % [best, high], 210, 240, 17, CREAM)
		_mission_chips(264)
		button(22, 260, 376, 36, open_missions)
	# The chosen character stands in the field. Tapping it opens the character shop.
	down(85, 300, 250, 250)
	var hop := absf(sin(ui_time * 2.2)) * 7
	pen.oval(210, 530, 84 - hop, 19, "#0c2a2266")
	unit(CAST[hero][1], 210, 410 - hop, 330)
	pen.restore()
	button(85, 300, 250, 250, open_shop)
	pen.text(CAST[hero][0], 210, 566, 28, WHITE)
	pen.text(CAST[hero][3], 210, 598, 16, CREAM)
	pill(30, 640, 360, 78, "탐험 시작", go_ready)
	daily_today()
	_feat_switch()
	pill(30, 732, 110, 56, "캐릭터", open_shop, false)
	pill(150, 732, 120, 56, "오늘의 도전", open_daily, not daily_paid)
	pill(280, 732, 110, 56, "랭킹", open_board, false)
	not_stored(806)


func go_home() -> void:
	buttons = []
	mode = "home"


## The trophy beside the sound switches. It lights up while a prize waits.
func _feat_switch() -> void:
	var ready := feats_ready() > 0
	var held := down(254, 16, 46, 46)
	panel_box(254, 16, 46, 46, 14, ICE if ready else "#ffffff3d" if held else "#0d1f2399", "#ffffff38", 1.5)
	pen.save()
	pen.translate(277, 39)
	pen.scale(.66, .66)
	icon("cup", 0, 0, GOLD)
	pen.restore()
	pen.restore()
	button(254, 16, 46, 46, open_feats)


func open_missions() -> void:
	sample("bookFlip1", .15)
	buttons = []
	mode = "missions"


## Today's three missions, larger, with what each pays and when they change.
func missions_ui() -> void:
	menu_back(true)
	coin_text(18, 39)
	pen.text("오늘의 임무", 210, 120, 36, WHITE)
	pen.text("하나 끝낼 때마다 +%d G, 셋 모두 끝내면 +%d G 더" % [MISSION_GOLD, MISSION_ALL], 210, 160, 16, CREAM)
	var list := missions_today()
	for i in 3:
		var m: Array = MISSIONS[list[i]]
		var y := 200.0 + i * 112
		var done: bool = mission_paid[i]
		_daily_card(y, 96)
		if done:
			pen.box(19, y, 382, 96, 16, "#a4ebd226", ICE, 2)
		pen.text(m[3], 44, y + 30, 21, WHITE, "left")
		var part := clampf(float(mission_got[i]) / m[2], 0, 1)
		pen.box(44, y + 58, 230, 8, 4, "#35544b")
		pen.box(44, y + 58, 230 * part, 8, 4, ICE if done else GOLD)
		pen.text("%d / %d" % [mission_got[i], m[2]], 286, y + 62, 15, "#b9cfc6", "left")
		pen.text("완료" if done else "+%d G" % MISSION_GOLD, 378, y + 30, 18, ICE if done else GOLD, "right")
	pen.text(daily_left().replace("새 도전까지", "새 임무까지"), 210, 560, 16, CREAM)
	pill(110, 740, 200, 52, "돌아가기", go_home, false)


func open_feats() -> void:
	sample("bookFlip1", .15)
	buttons = []
	mode = "feats"


func _feat_row(f: Array, y: float) -> void:
	var have := feat_value(f[2])
	var done: bool = have >= f[3]
	var paid := feats_paid.has(f[0])
	var ready: bool = done and not paid
	var held := down(19, y, 382, 33)
	panel_box(19, y, 382, 33, 11, ("#a4ebd266" if held else "#a4ebd238") if ready else "#0d1f2399", ICE if ready else "#ffffff22", 2 if ready else 1)
	if paid:
		pen.alpha = .55
	pen.save()
	pen.translate(43, y + 16.5)
	pen.scale(.42, .42)
	icon("cup", 0, 0, GOLD)
	pen.restore()
	fit(f[1], 66, y + 11, 15, 190, WHITE)
	var part := clampf(float(have) / f[3], 0, 1)
	pen.box(66, y + 23, 150, 4, 2, "#35544b")
	pen.box(66, y + 23, 150 * part, 4, 2, ICE if done else GOLD)
	pen.text("%d/%d" % [mini(have, f[3]), f[3]], 224, y + 24, 12, "#b9cfc6", "left")
	if paid:
		pen.text("받음", 385, y + 16.5, 15, ICE, "right")
	elif ready:
		pen.text("받기  %d G" % f[4], 385, y + 16.5, 16, GOLD, "right")
	else:
		pen.text("%d G" % f[4], 385, y + 16.5, 15, "#d0e3d8", "right")
	pen.alpha = 1
	pen.restore()
	if ready:
		button(19, y, 382, 37, feat_claim.bind(f[0]))


## Today's three missions in a row of small chips.
func _mission_chips(y: float) -> void:
	var list := missions_today()
	if not mission_paid.has(false):
		panel_box(22, y, 376, 28, 14, "#1d4a3fe6", GOLD, 1.5)
		star(128, y + 14, 9, 0, GOLD, "#5a3418")
		pen.text("오늘의 임무 모두 완료", 218, y + 14, 14, GOLD)
		return
	for i in 3:
		var m: Array = MISSIONS[list[i]]
		var x := 22.0 + i * 128
		var done: bool = mission_paid[i]
		panel_box(x, y, 120, 28, 14, "#1d4a3fe6" if done else "#0d1f23a6", ICE if done else null, 1.5)
		var t := "%s 완료" % m[1] if done else "%s %d/%d" % [m[1], mission_got[i], m[2]]
		fit(t, x + 60, y + 14, 14, 110, ICE if done else CREAM, "center")


func feats_ui() -> void:
	menu_back(true)
	pen.text("업적", 210, 54, 36, WHITE)
	coin_text(18, 39)
	pen.text("받은 보상 %d / %d" % [feats_paid.size(), FEATS.size()], 210, 88, 15, CREAM)
	for i in FEATS.size():
		_feat_row(FEATS[i], 104 + i * 35)
	pill(110, 740, 200, 52, "돌아가기", go_home, false)


func open_daily() -> void:
	sample("bookFlip1", .15)
	buttons = []
	mode = "daily"


func begin_daily() -> void:
	sample("handleCoins", .12)
	start({"daily": daily_today()})
	save()


## The result screen's retry plays the same kind of run again.
func again() -> void:
	if run_kit.get("daily", {}).size():
		begin_daily()
	else:
		begin_run()


func _daily_card(y: float, h: float) -> void:
	pen.box(19, y, 382, h, 16, "#0d1f23a6")
	pen.box(19, y, 382, h, 16, "#ffffff14", "#ffffff38", 1.5)


func daily_ui() -> void:
	var d := daily_today()
	var date := Time.get_date_dict_from_unix_time(d.day * 86400)
	menu_back(true)
	pen.text("오늘의 도전", 210, 96, 38, WHITE)
	pen.text("%d월 %d일  모두 같은 판이에요" % [date.month, date.day], 210, 136, 16, CREAM)
	coin_text(18, 39)
	sound_switches()
	_daily_card(172, 84)
	icon("skip", 53, 214, CREAM)
	pen.text(FIELDS[index_for(d.start)], 87, 200, 20, WHITE, "left")
	pen.text("웨이브 %d부터 시작" % d.start, 87, 230, 15, "#d0e3d8", "left")
	_daily_card(266, 84)
	if d.rule == "augs":
		icon(d.augs[0], 45, 308, aug_ink(d.augs[0]))
		icon(d.augs[1], 63, 308, aug_ink(d.augs[1]))
	else:
		icon("dash" if d.rule in ["dash", "crowd", "quick"] else "gold" if d.rule == "rich" else "score", 53, 308, CREAM)
	pen.text(d.title, 87, 294, 20, WHITE, "left")
	var line: String = d.line if d.rule != "augs" else "%s, %s" % [AUGMENTS[d.augs[0]], AUGMENTS[d.augs[1]]]
	fit(line, 87, 324, 15, 300, "#d0e3d8")
	_daily_card(360, 84)
	icon("gold", 53, 402, GOLD)
	pen.text("웨이브 %d 도달" % d.goal, 87, 388, 20, WHITE, "left")
	var streak := daily_run()
	pen.text("연속 성공 %d일" % streak if streak else "하루 한 번 보상", 87, 418, 15, GOLD if streak > 1 else "#d0e3d8", "left")
	pen.text("받음" if daily_paid else "%d G" % daily_prize(), 385, 402, 20, ICE if daily_paid else GOLD, "right")
	if not daily_paid and streak:
		pen.text("이어 가면 +%d G" % (daily_prize() - DAILY_PRIZE), 385, 426, 13, GOLD, "right")
	pen.text("오늘 최고 %s점" % commas(daily_best) if daily_best else "아직 도전 기록이 없어요", 210, 476, 17, CREAM)
	pen.text(daily_left(), 210, 504, 14, "#9fc4b6")
	unit(CAST[hero][1], 210, 580, 140)
	pill(30, 640, 360, 78, "도전 시작", begin_daily)
	pill(110, 732, 200, 56, "돌아가기", go_home, false)


func go_ready() -> void:
	buttons = []
	gear_note = ""
	mode = "ready"


func _gear_total() -> int:
	var n := 0
	for k in gear_picks:
		n += GEAR_PRICE[k]
	return n


func _gear_pool() -> Array:
	return range(LIMIT.size()).filter(func(k: int) -> bool: return LIMIT[k] > 0 and k != gear_aug)


## Red means short of gold, here and in the message line.
func _gear_ink(k: String) -> String:
	return GEAR_RED if _gear_total() + GEAR_PRICE[k] > bank else GOLD


func _refuse(t: String) -> void:
	gear_note = t
	sample("error_001", .105, 1.08)


func _gear_toggle(k: String, title: String) -> void:
	if gear_picks.erase(k):
		gear_note = ""
		sample("bookFlip1", .11, 1.1)
		return
	if k == "skip" and best < GEAR_SKIP_WAVE:
		_refuse("웨이브 %d에 도달하면 열려요. 지금 최고 %d" % [GEAR_SKIP_WAVE, best])
		return
	var short: int = _gear_total() + GEAR_PRICE[k] - bank
	if short > 0:
		_refuse("%s까지 %d G 부족해요" % [title, short])
		return
	gear_picks[k] = true
	gear_note = ""
	chime([659, 880], .061, .034)


## Paid and saved at once, so closing the game cannot lose or refund the result.
func _gear_roll() -> void:
	if ui_time < gear_spin:
		return
	var short: int = _gear_total() + GEAR_PRICE.aug - bank
	if short > 0:
		_refuse("증강 뽑기까지 %d G 부족해요" % short)
		return
	var pool := _gear_pool()
	bank -= GEAR_PRICE.aug
	gear_aug = pool[int(rnd.call() * pool.size())]
	gear_note = ""
	gear_spin = ui_time + .5
	save()
	sample("roll", .6)
	sample("reveal", .6, 1, .044, "reveal", 0, .5)


func begin_run() -> void:
	var cost := _gear_total()
	if bank < cost:
		_refuse("")
		return
	var kit := {"aug": gear_aug}
	for o in GEAR_ITEMS:
		kit[o[0]] = gear_picks.has(o[0])
	if cost:
		sample("handleCoins", .16)
	bank -= cost
	gear_aug = -1
	gear_picks.clear()
	gear_note = ""
	start(kit)
	save()


func _gear_card(x: float, y: float, w: float, on: bool, go: Callable) -> void:
	var held := down(x, y, w, 84)
	pen.box(x, y, w, 84, 16, "#0d1f23a6")
	pen.box(x, y, w, 84, 16, ICE + ("66" if held else "40") if on else "#ffffff30" if held else "#ffffff14", ICE if on else "#ffffff38", 2.0 if on else 1.5)
	button(x, y, w, 84, go)


func _gear_roll_card(y: float) -> void:
	var spin := ui_time < gear_spin
	var have := gear_aug >= 0
	var pool := _gear_pool()
	var k: int = pool[int(ui_time * 18) % pool.size()] if spin else gear_aug
	_gear_card(19, y, 382, have, _gear_roll)
	if have:
		icon(k, 53, y + 42, aug_ink(k))
	else:
		pen.save()
		pen.translate(53, y + 42)
		icon("chest", 0, 0, CREAM)
		pen.restore()
	pen.text("뽑는 중" if spin else AUGMENTS[k] if have else "증강 뽑기", 87, y + 28, 20, WHITE, "left")
	fit("어떤 증강이 나올까요" if spin else AUG_LINES[k] if have else "증강 하나를 들고 시작해요", 87, y + 58, 15, 206, "#d0e3d8")
	pen.text("다시 뽑기" if have else "뽑기", 385, y + 28, 16, WHITE, "right")
	pen.text("%d G" % GEAR_PRICE.aug, 385, y + 58, 17, _gear_ink("aug"), "right")
	pen.restore()


func _gear_item_card(k: String, title: String, x: float, y: float) -> void:
	var on := gear_picks.has(k)
	var shut := k == "skip" and best < GEAR_SKIP_WAVE
	_gear_card(x, y, 187, on, _gear_toggle.bind(k, title))
	if shut:
		pen.alpha = .5
	icon(k, x + 33, y + 42, CREAM)
	fit(title, x + 63, y + 28, 18, 116, WHITE)
	if shut:
		fit("도달하면 열려요", x + 63, y + 58, 15, 116, WHITE)
	else:
		pen.text("%d G" % GEAR_PRICE[k], x + 63, y + 58, 17, GOLD if on else _gear_ink(k), "left")
		if on:
			pen.text("선택", x + 174, y + 58, 16, ICE, "right")
	pen.restore()


func ready_ui() -> void:
	menu_back(true)
	pen.text("출발 준비", 210, 96, 38, WHITE)
	pen.text("한 판 동안 쓸 힘을 골라요", 210, 136, 16, CREAM)
	coin_text(18, 39)
	sound_switches()
	_gear_roll_card(190)
	for i in GEAR_ITEMS.size():
		_gear_item_card(GEAR_ITEMS[i][0], GEAR_ITEMS[i][1], 19 + i % 2 * 195, 286 + i / 2 * 96)
	var cost := _gear_total()
	var warn := gear_note if gear_note else "시작까지 %d G 부족해요" % (cost - bank) if cost > bank else ""
	fit(warn, 210, 512, 16, 380, GEAR_RED, "center")
	unit(CAST[hero][1], 210, 572, 150)
	pill(30, 640, 360, 78, "출발" + ("   %d G" % cost if cost else ""), begin_run, bank >= cost)
	pill(110, 732, 200, 56, "돌아가기", go_home, false)


# Character shop

func open_shop() -> void:
	sample("bookFlip1", .15)
	shop_from = mode
	buying = -1
	trail_buying = -1
	toast = ""
	mode = "shop"


func close_shop() -> void:
	buying = -1
	mode = shop_from


func select(i: int, confirm := false) -> void:
	var title: String = CAST[i][0]
	var price: int = CAST[i][2]
	var purchase := not owned.has(i)
	if purchase:
		if bank < price:
			toast = "%s 구매까지 %d G 남았어요" % [title, price - bank]
			buying = -1
			sample("error_001", .105, 1.08)
			return
		if not confirm or buying != i:
			ripple = {}
			buying = i
			confirm_at = ui_time + .31
			toast = ""
			sample("bookFlip1", .11, 1.3)
			return
		sample("handleCoins", .16)
		bank -= price
		owned.append(i)
		feats_check(true)
	hero = i
	save()
	buying = -1
	toast = title + " 선택 완료"
	var y := 177.0 + i * 107
	ripple = {"mode": "shop", "x": 66.0, "y": y + 49, "t": ui_time, "x0": 17.0, "y0": y}
	chime([523, 659, 784, 1046] if purchase else [659, 880], .061, .034)


func _cancel_buy() -> void:
	buying = -1
	ripple = {}


func shop_ui() -> void:
	curtain()
	pen.text("탐험대 상점", 26, 83, 34, WHITE, "left")
	pen.text("보유 골드   %d G" % bank, 27, 132, 18, GOLD, "left")
	_board_tab(236, "캐릭터", shop_tab == 0, _shop_show.bind(0), 117, 80)
	_board_tab(322, "꼬리", shop_tab == 1, _shop_show.bind(1), 117, 80)
	if shop_tab == 1:
		_trail_shop()
		return
	for i in CAST.size():
		@warning_ignore("integer_division")
		var y := 168.0 + i / 2 * 112
		var x := 17.0 + i % 2 * 197
		var on := i == hero
		var have := owned.has(i)
		var held := down(x, y, 189, 103)
		pen.box(x, y, 189, 103, 14, "#3d6759" if held else "#315b49" if on else "#1c3933", ICE if on else null, 2)
		pedestal(CAST[i][1], x + 44, y + 60, held or on)
		fit(CAST[i][0], x + 88, y + 24, 19, 94, WHITE)
		pen.text("돌진 %d회" % BASE_SLOTS[i], x + 88, y + 47, 13, "#b0d4c4", "left")
		if hero_best[i]:
			pen.text("W%d" % hero_best[i], x + 178, y + 47, 13, GOLD, "right")
		pen.text("충전 %s초" % num(delay_at(0, i)), x + 88, y + 64, 13, "#b0d4c4", "left")
		pen.text("선택 중" if on else "선택" if have else "%d G" % CAST[i][2], x + 88, y + 86, 16, ICE if have else GOLD, "left")
		pen.restore()
		button(x, y, 189, 103, select.bind(i), "hero", i)
	pen.text(toast if toast else CAST[hero][3], 210, 637, 15, GOLD)
	not_stored(661, 13)
	pill(49, 690, 322, 60, "돌아가기", close_shop)
	if buying < 0:
		return
	buttons = []
	var i := buying
	var price: int = CAST[i][2]
	pen.rect(0, 0, W, H, "#0a1415dc")
	pen.box(29, 190, 362, 421, 18, "#1d3d35")
	pen.text(CAST[i][0], 210, 237, 28, WHITE)
	pen.save()
	pen.translate(210, 333)
	pen.scale(1.56, 1.56)
	pedestal(CAST[i][1], 0, 0, true)
	pen.restore()
	pen.text(CAST[i][3], 210, 407, 16, WHITE)
	pen.text("구매 후 잔액", 210, 451, 15, ICE)
	pen.text("%d G" % (bank - price), 210, 484, 23, GOLD)
	pill(50, 527, 121, 59, "취소", _cancel_buy, false)
	pill(181, 527, 189, 59, "%d G로 구매" % price, select.bind(i, true), true, "buy")
	if ui_time < confirm_at:
		buttons.pop_back()
		pen.box(181, 527, 189, 60, 10, "#70453244")


func _shop_show(tab: int) -> void:
	shop_tab = tab
	buying = -1
	trail_buying = -1
	toast = ""
	sample("click_001", .1)


## A straight piece of trail for the shop, drawn the way the dash draws it.
func trail_sample(style: int, x: float, y: float, length: float, w: float) -> void:
	var pieces := ceili(length / 12)
	for j in pieces:
		var t := 1 - .55 * j / pieces
		pen.save()
		pen.translate(x + length - (j + 1) * 12, y)
		pen.alpha = .3 + .7 * t
		trail_piece(style, j + int(ui_time * 10), 12, w * sqrt(t), t, ICE)
		pen.restore()


func pick_trail(i: int) -> void:
	var title: String = TRAILS[i][0]
	var price: int = TRAILS[i][1]
	if trails_owned.has(i):
		trail_style = i
		trail_buying = -1
		save()
		toast = title + " 꼬리 선택 완료"
		chime([659, 880], .061, .034)
		return
	if bank < price:
		trail_buying = -1
		toast = "%s 꼬리까지 %d G 남았어요" % [title, price - bank]
		sample("error_001", .105, 1.08)
		return
	if trail_buying != i:
		trail_buying = i
		toast = "한 번 더 누르면 %d G로 구매해요" % price
		sample("bookFlip1", .11, 1.3)
		return
	bank -= price
	trails_owned.append(i)
	trail_style = i
	trail_buying = -1
	save()
	toast = title + " 꼬리 구매 완료"
	sample("handleCoins", .16)
	chime([523, 659, 784, 1046], .061, .034)


func _trail_shop() -> void:
	for i in TRAILS.size():
		@warning_ignore("integer_division")
		var y := 166.0 + i / 2 * 68
		var x := 17.0 + i % 2 * 197
		var on := i == trail_style
		var have := trails_owned.has(i)
		var held := down(x, y, 189, 64)
		pen.box(x, y, 189, 64, 14, "#3d6759" if held else "#315b49" if on else "#1c3933", ICE if on else GOLD if trail_buying == i else null, 2)
		pen.save()
		pen.clip(x + 6, y + 6, 177, 52)
		trail_sample(i, x + 14, y + 44, 158, 7)
		pen.restore()
		fit(TRAILS[i][0], x + 16, y + 19, 18, 100, WHITE)
		var state := "선택 중" if on else "선택" if have else "구매" if trail_buying == i else "%d G" % TRAILS[i][1]
		pen.text(state, x + 173, y + 19, 16, ICE if have else GOLD, "right")
		pen.restore()
		button(x, y, 189, 64, pick_trail.bind(i))
	var show := trail_buying if trail_buying >= 0 else trail_style
	pen.box(17, 512, 386, 96, 14, "#1c3933")
	pen.save()
	pen.clip(23, 518, 374, 84)
	trail_sample(show, 40, 560, 250, 15)
	hero_art(318, 560, hero_size(), false)
	pen.restore()
	pen.text(toast if toast else "돌진 꼬리 모양만 바뀌어요", 210, 637, 15, GOLD)
	not_stored(661, 13)
	pill(49, 690, 322, 60, "돌아가기", close_shop)


## Up to two decimals, without trailing zeros.
static func num(v: float) -> String:
	return String.num(v, 2).trim_suffix(".0")


static func commas(n: int) -> String:
	var t := str(n)
	var i := t.length() - 3
	while i > 0:
		t = t.insert(i, ",")
		i -= 3
	return t


# Leaderboard

func open_board() -> void:
	sample("bookFlip1", .15)
	board_day = run_kit.get("daily", {}).get("day", 0) if mode == "lost" else 0
	board_from = mode
	board_note = ""
	buttons = []
	mode = "board"


func close_board() -> void:
	buttons = []
	mode = board_from


func edit_name() -> void:
	if name_box:
		return
	name_box = CanvasLayer.new()
	var shade := ColorRect.new()
	shade.color = Color.html("#07131acc")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_box.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Sits in the upper half, clear of the phone's keyboard.
	centre.anchor_bottom = .62
	shade.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	centre.add_child(column)
	var tip := Label.new()
	tip.text = "랭킹에 올릴 이름"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_override("font", pen.font)
	tip.add_theme_font_size_override("font_size", 22)
	tip.add_theme_color_override("font_color", Color.html(CREAM))
	column.add_child(tip)
	var input := LineEdit.new()
	input.text = board_open().name
	input.placeholder_text = "최대 %d글자" % NAME_MAX
	input.max_length = 24
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size = Vector2(260, 60)
	input.add_theme_font_override("font", pen.font)
	input.add_theme_font_size_override("font_size", 24)
	input.add_theme_color_override("font_color", Color.html(WHITE))
	for state in ["normal", "focus"]:
		input.add_theme_stylebox_override(state, _panel("#12312b", ICE))
	column.add_child(input)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var close := func() -> void:
		name_box.queue_free()
		name_box = null
	var done := func(_text := "") -> void:
		if clean_name(input.text).is_empty():
			input.grab_focus()
			return
		board_rename(input.text)
		close.call()
	for o in [["취소", "#294940", WHITE, close], ["저장", "#ffcb70", "#26221c", done]]:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size = Vector2(125, 54)
		b.add_theme_font_override("font", pen.font)
		b.add_theme_font_size_override("font_size", 20)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, Color.html(o[2]))
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, _panel(o[1]))
		b.pressed.connect(o[3])
		row.add_child(b)
	input.text_submitted.connect(done)
	add_child(name_box)
	input.grab_focus()
	input.select_all()


static func _panel(fill: String, edge := "") -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = Color.html(fill)
	out.set_corner_radius_all(12)
	out.set_content_margin_all(10)
	if edge:
		out.set_border_width_all(2)
		out.border_color = Color.html(edge)
	return out


func _board_row(r: Dictionary, place: int, y: float) -> void:
	var me: bool = r.name == board_me()
	panel_box(19, y, 382, 49, 13, "#a4ebd238" if me else "#0d1f2399", ICE if me else "#ffffff22", 2 if me else 1)
	if place <= 3:
		star(45, y + 25, 16, 0, ["#ffd15c", "#d5e2ea", "#e0a070"][place - 1], "#3a2a1c")
		pen.text(str(place), 45, y + 26, 15, "#3a2a1c")
	else:
		pen.text(str(place), 45, y + 26, 18, "#b9cfc6")
	# A portrait cut to a rounded window.
	var points := pen.round_shape(68, y + 3, 44, 43, 9)
	var uvs := PackedVector2Array()
	for q in points:
		uvs.append(Vector2((q.x - 66) / 48, (q.y - y) / 48))
	toon("toys/" + CAST[r.hero][1] + "_face")
	pen.textured(points, uvs, toy_face(CAST[r.hero][1]), Color.WHITE)
	pen.shader(RID())
	fit(r.name, 120, y + 17, 18, 128, ICE if me else WHITE)
	pen.text("웨이브 %d" % r.wave, 120, y + 36, 13, "#b9cfc6", "left")
	fit(commas(r.score), 389, y + 26, 21, 122, GOLD, "right")


func _board_show(day: int) -> void:
	board_day = day
	sample("click_001", .1)


func _board_tab(x: float, label: String, on: bool, go: Callable, y := 78.0, w := 130.0) -> void:
	var held := down(x, y, w, 30)
	panel_box(x, y, w, 30, 10, ICE if on else "#41675b" if held else "#0d1f2399")
	pen.text(label, x + w / 2, y + 15, 15, "#10302a" if on else WHITE)
	pen.restore()
	button(x, y, w, 30, go)


func board_ui() -> void:
	menu_back(true)
	pen.text("랭킹", 210, 54, 36, WHITE)
	var today: int = day_now.call()
	_board_tab(76, "전체 기록", board_day == 0, _board_show.bind(0))
	_board_tab(214, "오늘의 도전", board_day == today, _board_show.bind(today))
	var held := down(19, 116, 382, 50)
	panel_box(19, 116, 382, 50, 14, "#ffffff3d" if held else "#0d1f2399", "#ffffff38", 1.5)
	pen.text("내 이름", 37, 142, 15, "#b9cfc6", "left")
	fit(board_me(), 104, 142, 20, 190, WHITE)
	pen.text("바꾸기", 385, 142, 16, GOLD, "right")
	pen.restore()
	button(19, 116, 382, 50, edit_name)
	var list := board_list(board_day)
	for i in mini(list.size(), BOARD_ROWS):
		var at := i
		# Always keep the player's own line in view.
		if i == BOARD_ROWS - 1:
			for j in range(BOARD_ROWS, list.size()):
				if list[j].name == board_me():
					at = j
		_board_row(list[at], at + 1, 178 + i * 54)
	if list.is_empty():
		unit(CAST[hero][1], 210, 330, 150)
		pen.text("아직 기록이 없어요", 210, 440, 24, WHITE)
		pen.text("첫 번째 이름을 남겨 보세요", 210, 474, 16, CREAM)
	fit(board_note, 210, 626, 15, 370, ICE, "center")
	if board_day:
		pill(30, 644, 360, 72, "오늘의 도전", open_daily)
	else:
		pill(30, 644, 360, 72, "탐험 시작", go_ready)
	pill(110, 732, 200, 56, "돌아가기", close_board, false)


# Pause and results stand on the arena of the run. All movement uses menu time.

func _camp() -> void:
	draw_map(field)
	pen.fade_rect(0, 0, W, 190, "#0b2420f0", "#0b242018")
	pen.fade_rect(0, 190, W, 70, "#0b242018", "#122a26")
	pen.rect(0, 260, W, H - 260, "#122a26")
	footing(210, 221, 34)
	unit(CAST[hero][1], 210, 192, 152)


func _resume() -> void:
	mode = resume_to
	resume_sound()


func camp_menu() -> void:
	_camp()
	var paused := mode == "pause"
	pen.text("잠시 멈춤" if paused else "탐험 종료", 210, 57, 34, WHITE)
	pen.text("웨이브 %d     %s" % [room, CAST[hero][0]], 210, 99, 16, ICE)
	if paused:
		_paused()
	else:
		_result()
	not_stored(760)


func _paused() -> void:
	for i in cap:
		pen.text("♥", 210 + (i - (cap - 1) / 2.0) * 29, 278, 23, "#ff8079" if i < hp else "#53655a")
	pen.text("돌진 %d회     한 칸 충전 %.2f초" % [slots(), delay()], 210, 312, 16, CREAM)
	pen.text(CAST[hero][3], 210, 340, 15, ICE)
	for i in perks.size():
		var k: int = perks[i]
		var x := 210 + (i % 4 - (mini(4, perks.size() - i / 4 * 4) - 1) / 2.0) * 94
		var y := 365 + i / 4 * 27 if perks.size() > 8 else 376 + i / 4 * 49
		pen.save()
		pen.translate(x - 18, y)
		pen.scale(.67, .67)
		icon(k, 0, 0, aug_ink(k))
		pen.restore()
		pen.text("Lv.%d" % levels[k], x + 17, y, 14, CREAM)
		if perks.size() <= 8:
			pen.text(AUGMENTS[k], x, y + 20, 12, ICE)
	if perks.is_empty():
		pen.text("초록 결정을 모으면 돌진을 강화할 수 있어요", 210, 388, 15, GOLD)
		pen.text("보스는 하트 2개를 떨어뜨려요", 210, 417, 14, CREAM)
	pill(48, 473, 324, 58, "계속하기", _resume)
	sound_switches()
	pill(48, 547, 324, 55, "골드를 챙겨 돌아가기", give_up, false)
	pen.text("획득 %d G     보유 %d G" % [earned, bank], 210, 640, 16, GOLD)
	fit(run_line(), 210, 672, 15, 380, CREAM, "center")
	if pairs_done():
		fit(pair_line(), 210, 702, 14, 380, GOLD, "center")
	fit(mission_line(), 210, 732 if pairs_done() else 702, 14, 380, ICE, "center")


## The finished augment pairs and what they add.
func pair_line() -> String:
	var bits := []
	for pair in PAIRS:
		if levels[pair[0]] > 0 and levels[pair[1]] > 0:
			bits.append("%s+%s" % [AUGMENTS[pair[0]], AUGMENTS[pair[1]]])
	# More than three pairs would shrink past reading, so they are counted instead.
	if bits.size() > 3:
		return "궁합 %d개   점수 +%d%%" % [bits.size(), roundi(PAIR_SCORE * 100 * pairs_done())]
	return "궁합 %s   점수 +%d%%" % ["  ".join(bits), roundi(PAIR_SCORE * 100 * pairs_done())]


## Today's missions in one line, for the pause screen.
func mission_line() -> String:
	var list := missions_today()
	if not mission_paid.has(false):
		return "오늘의 임무 모두 완료"
	var bits := []
	for i in 3:
		var m: Array = MISSIONS[list[i]]
		bits.append("%s 완료" % m[1] if mission_paid[i] else "%s %d/%d" % [m[1], mission_got[i], m[2]])
	return "오늘의 임무  " + "   ".join(bits)


## This run so far, for the pause screen.
func run_line() -> String:
	var bits := ["처치 %d" % kills, "최고 %d콤보" % record]
	if dodges:
		bits.append("회피 %d" % dodges)
	if clean_waves:
		bits.append("무사 통과 %d" % clean_waves)
	return "    ".join(bits)


## Beat the old best score (not the very first run).
func new_record() -> bool:
	return high_before > 0 and score > high_before and not run_kit.get("daily", {}).size()


## Paper bits drifting down behind a new record.
func _confetti() -> void:
	var cols := [GOLD, "#ff8f87", ICE, "#b8f28a", "#d3b6ff"]
	for i in 34:
		var h := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var x := 20 + h * 380 + 14 * sin(ui_time * (1.3 + h) + i)
		var y := fposmod(ui_time * (70 + 60 * h) + i * 97, 760) + 110
		pen.save()
		pen.translate(x, y)
		pen.rotate(ui_time * (2 + 3 * h) + i)
		pen.scale(1, .35 + .65 * absf(sin(ui_time * 4 + i)))
		pen.rect(-4, -6, 8, 12, cols[i % cols.size()])
		pen.restore()


func _result() -> void:
	if new_record():
		_confetti()
		pen.box(148, 236, 124, 30, 15, "#ffcb70")
		pen.text("최고 기록!", 210, 251, 16, "#26221c")
		if not cheered:
			cheered = true
			chime([523, 659, 784, 1046, 1318], .08, .05)
	pen.text("%d 점" % score, 210, 300, 41, GOLD)
	var at := board_place()
	var today: Dictionary = run_kit.get("daily", {})
	var line := "오늘 최고 %s점" % commas(maxi(score, daily_best)) if today.size() else "최고 %d점     최고 웨이브 %d" % [maxi(score, high), best]
	if at.size():
		line = "%d위%s     " % [at.rank, " 신기록" if at.record else ""] + line
	pen.text(line, 210, 347, 16, CREAM)
	var counts := ["처치 %d" % kills, "돌진 %d" % swipes]
	if run_elites:
		counts.append("왕관 %d" % run_elites)
	if dodges:
		counts.append("회피 %d" % dodges)
	counts.append("최고 %d콤보" % record)
	fit(("    " if counts.size() > 3 else "     ").join(counts), 210, 392, 17, 380, WHITE, "center")
	var bits := ["전투 %.1f초" % run_time]
	if clean_waves:
		bits.append("무사 통과 %d" % clean_waves)
	if sum_best:
		bits.append("한 콤보 +%s" % commas(sum_best))
	if run_buys:
		bits.append("상인 %d번" % run_buys)
	bits.append("획득 +%d G" % earned)
	var line2 := ("    " if bits.size() > 2 else "     ").join(bits)
	fit(line2, 210, 426, 16, 380, ICE, "center")
	if today.size() and not demise.size():
		pen.text("오늘의 도전  %s" % ("성공" if room >= today.goal else "웨이브 %d까지" % today.goal), 210, 466, 16, GOLD)
	if demise.size():
		pen.text("%s에 쓰러졌어요" % demise.why, 210, 466, 16, RED)
	if run_missions:
		var busy: bool = demise.size() > 0 or today.size() > 0
		pen.text("오늘의 임무 %d개 완료  +%d G" % [run_missions, run_missions * MISSION_GOLD], 210, 490 if busy else 466, 15, GOLD)
	pill(49, 512, 322, 62, "한 번 더", again)
	pill(49, 592, 156, 58, "메인 화면", go_home, false)
	pill(215, 592, 156, 58, "랭킹", open_board, false)
	if at.size():
		var tip := ""
		if at.next.size():
			tip = "%d위 %s까지 %d점" % [at.rank - 1, at.next.name, at.next.score - score + 1]
		elif board_list(board_run.daily).size() > 1:
			tip = "지금 1위예요. 자리를 지켜 보세요"
		fit(tip, 210, 696, 18, 330, ICE, "center")
	pen.text(feat_line(), 210, 670, 15, ICE if feats_ready() else CREAM)
	pen.text("보유 %d G" % bank, 210, 728, 18, GOLD)


# Drawn over a frozen fight

## Each stat is [label, now, next]. now is empty for a new augment.
func _aug_stats(k: int) -> Array:
	var l: int = levels[k]
	var pct := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	match k:
		0: return [["반사 후 속도", pct.call(.82 + .035 * l), pct.call(.855 + .035 * l)]]
		1: return [["범위", str(62 + 18 * l) if l else "", str(80 + 18 * l)], ["피해", str((l + 1) / 2) if l else "", str((l + 2) / 2)]]
		2: return [["공격 폭", str(26 + 8 * l), str(34 + 8 * l)]]
		3: return [["유도탄", "%d발" % l if l else "", "%d발" % (l + 1)], ["돌진당 최대", "%d발" % (2 * l) if l else "", "%d발" % (2 * l + 2)]]
		5: return [["피해", "+%d" % l, "+%d" % (l + 1)], ["거리", pct.call(1 - .1 * l), pct.call(.9 - .1 * l)]]
		7: return [["돌진", "%d회" % slots_at(l, hero), "%d회" % slots_at(l + 1, hero)], ["한 칸 충전", "%.2f초" % delay_at(l, hero), "%.2f초" % delay_at(l + 1, hero)]].filter(func(s: Array) -> bool: return s[1] != s[2])
		8: return [["분신 피해", "", "1"]]
		9: return [["반사탄 피해", str(1 + l) if l else "", str(2 + l)]]
		10: return [["무적", "%.2f초" % (.2 + .15 * l) if l else "", "%.2f초" % (.35 + .15 * l)]]
		11: return [["충돌 피해", "", "1"]]
		12: return [["등 뒤 피해", "", "+1"]]
		13: return [["충전 보너스", "18%", "35%"]]
		14: return [["불길", "", "2.2초"], ["피해", "", "1"], ["같은 적", "", "%.1f초마다" % FIRE_GAP]]
		15: return [["번개", "%d번" % l if l else "", "%d번" % (l + 1)], ["피해", "", str(base_damage())]]
		16: return [["범위", "%d" % POP_R[l] if l else "", "%d" % POP_R[l + 1]], ["피해", str(l + rank / 12) if l else "", str(l + 1 + rank / 12)]]
		17: return [["조각", "%d개" % (2 * l) if l else "", "%d개" % (2 * l + 2)], ["피해", "", str(mirror_damage())]]
		18: return [["골드", pct.call(1 + GREED_GOLD * l) if l else "", pct.call(1 + GREED_GOLD * (l + 1))], ["점수", pct.call(1 + GREED_SCORE * l) if l else "", pct.call(1 + GREED_SCORE * (l + 1))], ["하트", "", "-1"]]
		19: return [["방패 피해", str(l) if l else "", str(l + 1)]]
		20: return [["최대 피해", "+%d" % (2 * l) if l else "", "+%d" % (2 * l + 2)]]
		21: return [["처치 수", "%d명" % REAP_KILLS[l] if l else "", "%d명" % REAP_KILLS[l + 1]], ["회복", "", "♥ 1"]]
	return []


## A card's colour, for old and new augments alike.
func aug_ink(k: int) -> String:
	return ELEMENT[k] if k < ELEMENT.size() else NEW_INK[k - ELEMENT.size()]


## Chips read left to right: label, old value, arrow, new value.
func _stat_chips(stats: Array, x: float, y: float, room: float, color: String) -> void:
	var size := 13.0
	var gap := 7.0
	var widths := []
	var total := gap * (stats.size() - 1)
	for s in stats:
		var w: float = pen.measure(s[0], size) + pen.measure(s[2], size) + (pen.measure(s[1], size) + 26 if s[1] else 8.0) + 16
		widths.append(w)
		total += w
	var k := minf(1, room / total)
	pen.save()
	pen.translate(x, y)
	pen.scale(k, k)
	var at := 0.0
	for i in stats.size():
		var s: Array = stats[i]
		pen.box(at, -11, widths[i], 22, 8, "#06141899", color + "55", 1)
		var u := at + 8
		pen.text(s[0], u, 0, size, "#b9cfc6", "left")
		u += pen.measure(s[0], size) + 8
		if s[1]:
			pen.text(s[1], u, 0, size, "#dfe9e4", "left")
			u += pen.measure(s[1], size) + 4
			pen.poly([u + 2, -4, u + 9, 0, u + 2, 4], color)
			u += 14
		pen.text(s[2], u, 0, size, color, "left")
		at += widths[i] + gap
	pen.restore()


func _pick(k: int, y: float) -> void:
	reward = {"x": 75.0, "y": y + 50, "t": ui_time}
	take(k)
	if mode == "pick":
		reward = {}


## The battlefield stays on screen, frozen and dimmed, under three glass panels.
func pick_ui() -> void:
	var t := ui_time - reveal
	pen.rect(0, 0, W, H, Color(6 / 255.0, 17 / 255.0, 20 / 255.0, .72 * clampf(t / .16, 0, 1)))
	if choices.size() and choices[0] < 0:
		_chest_ui(t)
		return
	pen.text("레벨 %d" % (rank - stock + 2), 210, 222, 17, GOLD)
	pen.text("강화 선택", 210, 256, 30, WHITE)
	for i in choices.size():
		var k: int = choices[i]
		var y := 294.0 + i * 116
		var u := clampf((t - i * .055) / .24, 0, 1)
		var held := down(34, y, 352, 106)
		pen.alpha = u
		pen.translate(0, pow(1 - u, 3) * 26)
		var tier: String = TIERS[4 if levels[k] and levels[k] == LIMIT[k] - 1 else levels[k]]
		panel_box(34, y, 352, 106, 18, "#0d1f2399")
		pen.box(34, y, 352, 106, 18, tier + ("66" if held else "3d"), tier + "b0", 1.5)
		icon(k, 75, y + 50, aug_ink(k))
		pen.text(AUGMENTS[k], 116, y + 26, 22, WHITE, "left")
		if not levels[k] and pair_of(k) >= 0:
			pen.text("궁합 " + AUGMENTS[pair_of(k)], 366, y + 26, 15, GOLD, "right")
		else:
			pen.text("Lv.%d → %d" % [levels[k], levels[k] + 1] if levels[k] else "신규", 366, y + 26, 15, tier, "right")
		fit(AUG_LINES[k], 116, y + 54, 16, 252, "#eef5f0")
		_stat_chips(_aug_stats(k), 116, y + 83, 252, tier)
		pen.restore()
		if u > .7:
			button(34, y, 352, 106, _pick.bind(k, y), "card", i)
	if stock > 1:
		pen.text("선택 후 %d번 더 강화해요" % (stock - 1), 210, 656, 15, CREAM)
	if can_reroll() and t > .3:
		pill(120, 684, 180, 50, "다시 뽑기  %d번" % rerolls, reroll, false)


## The same three panels, holding the boss's chests.
func _chest_ui(t: float) -> void:
	var shop := choices.has(MERCH_HEART)
	pen.text("보스 처치  %.1f초" % boss_took if boss_took > 0 else "보스 처치", 210, 222, 17, GOLD)
	pen.text("떠돌이 상인" if shop else "보물 상자 하나 열기", 210, 256, 30, WHITE)
	var rows := [
		["골드 주머니", "+%d G를 바로 받아요" % chest_gold(), GOLD],
		["하트 상자", "하트 2칸 회복" if hp < cap else "최대 하트 +1칸, 1칸 회복", "#ff8079"],
		["강화 상자", "강화를 하나 더 골라요" if pool_now().size() else "+%d G를 바로 받아요" % chest_gold(), ICE]]
	if shop:
		rows[1] = ["큰 하트", "최대 하트 +1칸, 모두 회복", "#ff8079"]
		rows[2] = ["강화 두 번", "강화를 두 번 골라요" if pool_now().size() else "더 배울 강화가 없어요", ICE]
		pen.text("가진 골드 %d G" % bank, 210, 656, 16, CREAM)
		pen.box(80, 682, 260, 40, 20, "#0d1f23cc")
		fit("\"%s\"" % merchant_line(), 210, 702, 16, 240, WHITE, "center")
	for i in choices.size():
		var row: Array = rows[i]
		var y := 294.0 + i * 116
		var u := clampf((t - i * .055) / .24, 0, 1)
		var held := down(34, y, 352, 106)
		pen.save()
		pen.alpha = u
		pen.translate(0, pow(1 - u, 3) * 26)
		panel_box(34, y, 352, 106, 18, "#0d1f2399")
		pen.box(34, y, 352, 106, 18, row[2] + ("66" if held else "3d"), row[2] + "b0", 1.5)
		pen.save()
		pen.translate(75, y + 54)
		pen.scale(1.25, 1.25)
		var k: int = choices[i]
		icon("gold" if k == CHEST_GOLD else "heart" if k == CHEST_HEART or k == MERCH_HEART else "chest", 0, 0, row[2])
		pen.restore()
		pen.text(row[0], 116, y + 36, 22, row[2], "left")
		fit(row[1], 116, y + 70, 16, 252, "#eef5f0")
		var cost := price(choices[i])
		if cost:
			pen.text("%d G" % cost, 366, y + 36, 18, GOLD if can_buy(choices[i]) else "#8a8a80", "right")
		if not can_buy(choices[i]):
			panel_box(34, y, 352, 106, 18, "#0d1f2399")
		pen.restore()
		if u > .7:
			button(34, y, 352, 106, _pick.bind(choices[i], y), "card", i)


## Over the defeat, which already darkens the field.
func revive_ui() -> void:
	if ui_time - revive_seen > .15:
		revive_at = ui_time
	revive_seen = ui_time
	var open := clampf((ui_time - revive_at) / .35, 0, 1)
	pen.rect(0, 0, W, H, fade("#0a1415", .235 * open))
	pen.save()
	pen.alpha = open
	pen.box(29, 238, 362, 316, 18, "#1d3d35")
	pen.text("다시 일어날까요?", 210, 286, 30, WHITE)
	fit("%s에 쓰러졌어요" % demise.why, 210, 333, 18, 320, CREAM, "center")
	pen.text("웨이브 %d     %d 점" % [room, score], 210, 370, 16, ICE)
	pen.text("보유 %d G" % bank, 210, 430, 20, GOLD)
	var before := buttons.size()
	pill(48, 475, 121, 59, "그만하기", give_up, false)
	pill(179, 475, 194, 59, "%d G로 부활" % revive_cost(), revive, true, "buy")
	if open < 1:
		buttons.resize(before)
	pen.restore()


func wave_banner() -> void:
	var wave := room + 1
	var major := boss_wave(wave)
	var danger := major or wave % 5 == 3
	var t := 1 - rest / REST_TIME
	var f := clampf(minf(t * 6, (1 - t) * 6), 0, 1)
	pen.save()
	pen.alpha = f
	pen.rect(0, 92, W, H - 92, "#270e1cb8" if danger else "#0a1d19aa")
	pen.translate(210, 397 + 26 * (1 - f) ** 2)
	if danger:
		unit(("boss_guard" if guard_wave(wave) else "boss_mage") if major else "lancer" if wave % 10 == 3 else "king_card", 0, -74, 129)
	pen.text(("BOSS" if major else "MINI BOSS") if danger else FIELDS[index_for(wave)], 0, -12, 23, "#ffb277" if danger else ICE)
	pen.text("WAVE %02d" % wave, 0, 35, 52, WHITE)
	if danger:
		var who := boss_intro(wave, major)
		pen.text(who[0], 0, 82, 24, GOLD)
		pen.text(who[1], 0, 111, 16, "#f3e6cf")
	pen.restore()


## The name and one hint for the boss or mini boss that opens this wave.
static func boss_intro(wave: int, major := wave % 5 == 0) -> Array:
	if major and guard_wave(wave):
		return ["태엽 왕", "방패 뒤를 노려요. 화나면 내려찍어요"]
	if major:
		return ["장난감 상자", "폭탄을 던져요. 화나면 딱딱이를 토해요"]
	if wave % 10 == 3:
		return ["큰 " + KINDS[5][0], KIND_TIPS[5]]
	return [CARD_KING, "카드 다섯 장을 연달아 던져요"]


func first_guide() -> void:
	var u := fmod(clock, 1.8) / 1.8
	pen.box(55, 518, 310, 46, 12, "#10291ee6")
	pen.text("아래로 당겼다 놓아 두 적을 맞혀요", 210, 541, 17, WHITE)
	pen.save()
	pen.alpha = 1 - maxf(0, (u - .78) / .22)
	var y := 571 + 100 * smooth(u * 1.6)
	pen.line(286, 571, 286, y, "#65412b", 5)
	pen.line(286, 571, 286, y, CREAM, 2)
	pen.ring(286, y, 11, "#443026")
	pen.ring(286, y, 8, CREAM)
	pen.poly([277, 677, 286, 683, 295, 677, 286, 690], GOLD)
	pen.restore()


## The tap ripple, and the star that flies from a picked card to the hero.
func touch_art() -> void:
	if reward.size():
		var u: float = (ui_time - reward.t) / .48
		if u < 1:
			var x: float = reward.x + (p.x - reward.x) * u
			var y: float = reward.y + (p.y - reward.y) * u - 72 * sin(PI * u)
			pen.save()
			pen.alpha = 1 - u * u
			pen.glow(x, y, 45, "#ffd35baa")
			star(x, y, 17, u * TAU, GOLD, "#fff7dc")
			pen.restore()
		else:
			reward = {}
	if ripple.size() and ripple.mode != mode:
		ripple = {}
	if ripple.is_empty():
		return
	var u: float = (ui_time - ripple.t) / .32
	if u >= 1:
		ripple = {}
		return
	pen.save()
	pen.alpha = 1 - u
	pen.ring(ripple.x, ripple.y, 7 + 24 * u, CREAM, 2)
	for j in 5:
		glint(ripple.x + cos(j * 1.257) * u * 44, ripple.y + sin(j * 1.257) * u * 44, 5, GOLD)
	pen.restore()
