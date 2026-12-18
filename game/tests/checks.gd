extends Node
## Saving, shop, names and broken files. Run: godot --headless --path . res://tests/checks.tscn

const Core := preload("res://src/core.gd")
const SAVE := "user://check_save.json"
const BOARD := "user://check_board.json"
var failed := 0


func expect(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("ok    " if ok else "FAIL  ", what)


func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


## Every check runs on the same day and clock, so daily missions and challenges never
## depend on when the checks are run. Pass -- --day=N to try another day.
func test_day() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day="):
			return int(a.trim_prefix("--day="))
	return 20500


func fresh() -> Node2D:
	var game: Node2D = load("res://tests/replay.gd").new()
	var day := test_day()
	game.day_now = func() -> int: return day
	game.local_now = func() -> float: return day * 86400.0 + 13 * 3600 + 20 * 60
	game.prepare({})
	game.save_path = SAVE
	game.board_path = BOARD
	add_child(game)
	return game


func drop(game: Node2D) -> void:
	remove_child(game)
	game.queue_free()


func clear() -> void:
	for path in [SAVE, BOARD]:
		DirAccess.remove_absolute(path)


func _ready() -> void:
	clear()
	var g := fresh()
	expect("first launch starts empty", g.bank == 0 and g.owned == [0] and g.hero == 0 and g.sound and g.music)
	g.bank = 100
	g.open_shop()
	g.select(1)
	expect("first tap only asks", g.bank == 100 and g.buying == 1)
	g.select(1, true)
	g.select(1, true)
	expect("double tap pays once", g.bank == 40 and g.owned == [0, 1] and g.hero == 1)
	g.select(3)
	expect("too expensive is refused", g.bank == 40 and g.buying == -1 and g.toast.contains("170"))
	g.toggle_music()
	drop(g)
	g = fresh()
	expect("purchase and settings survive a restart", g.bank == 40 and g.owned == [0, 1] and g.hero == 1 and not g.music)
	g._gear_roll()
	var rolled: int = g.gear_aug
	expect("rolled augment is paid", g.bank == 25 and rolled >= 0)
	drop(g)
	g = fresh()
	expect("rolled augment survives a restart", g.gear_aug == rolled and g.bank == 25)
	g.begin_run()
	expect("the run starts with it and it is used up", g.levels[rolled] == 1 and g.gear_aug == -1 and g.mode == "play")
	g.pause()
	expect("pause", g.mode == "pause")
	g._go_back()
	expect("back resumes", g.mode == "play")
	g.score = 1234
	g.give_up()
	expect("score reaches the board once", g.board_list().size() == 1 and g.board_list()[0].name == "탐험가")
	g.edit_name()
	var input: LineEdit = g.name_box.find_children("*", "LineEdit", true, false)[0]
	input.text = "  뷁쀍  감자왕임 "
	input.text_submitted.emit(input.text)
	await get_tree().process_frame
	expect("name is cleaned and claims the run", g.board_me() == "뷁쀍 감자왕임" and g.board_list()[0].name == "뷁쀍 감자왕임" and g.name_box == null)
	expect("the typeface shows or falls back for rare letters", g.pen.measure("뷁쀍", 20) > 20)
	drop(g)
	g = fresh()
	expect("board survives a restart", g.board_list().size() == 1 and g.board_list()[0].score == 1234 and g.high == 1234)
	drop(g)
	for text in ["", "{", "[]", "null", "{\"bank\":-5,\"owned\":\"x\",\"hero\":99,\"best\":1.5,\"high\":null,\"aug\":4}", "{\"bank\":1e30,\"owned\":[70,\"a\",null],\"hero\":\"2\"}"]:
		put(SAVE, text)
		put(BOARD, text)
		g = fresh()
		g.frame(.016)
		g.open_board()
		g.frame(.016)
		expect("broken file: " + text.left(30), g.bank == 0 and g.owned == [0] and g.hero == 0 and g.gear_aug == -1 and g.board_list().is_empty())
		drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 4
	g.next_wave()
	for i in 80:
		g.frame(.016)
	var king: Variant = null
	for e in g.foes:
		if e.guard:
			king = e
	expect("wave 5 brings the shield king", king != null)
	g.harm(king, king.h - king.full / 2, Core.Pt.new(king.x - cos(king.angle) * 60, king.y - sin(king.angle) * 60), true)
	expect("half life makes him angry", king.rage and king.h > 0)
	g.hp = 99
	var slammed := false
	var dizzy := false
	for i in 900:
		g.frame(.016)
		slammed = slammed or king.slam != null
		if king.dazed > 0 and not dizzy:
			dizzy = true
			var front := Core.Pt.new(king.x + cos(king.angle) * 60, king.y + sin(king.angle) * 60)
			expect("a dizzy king can be hit from the front", g.vulnerable(king, front) and not g.shield(king))
	expect("an angry king marks a slam and gets dizzy", slammed and dizzy)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.foes.clear()
	g.portals.clear()
	g.spawn_left = 0
	g.enemy(3, 210, 487, 0)
	g.foes[0].swing = true
	g.inv = 0
	var hearts: int = g.hp
	for i in 60:
		g.frame(.016)
	expect("the drum monkey's ring reaches past its swing", g.hp == hearts - 1 and g.p.y - 487 > 86)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 2
	g.next_wave()
	var cash1: int = g.bank
	g.rest_now()
	expect("a wave with no hearts lost pays extra", g.clean_waves == 1 and g.bank == cash1 + 2 + g.CLEAN_GOLD)
	g.next_wave()
	g.hurt(false, "test", g.p)
	cash1 = g.bank
	g.rest_now()
	expect("a scratched wave does not", g.clean_waves == 1 and g.bank == cash1 + 2)
	for i in 3:
		g.next_wave()
		cash1 = g.bank
		g.rest_now()
	expect("clean waves in a row pay more", g.clean_run == 3 and g.bank == cash1 + 2 + g.CLEAN_GOLD + 2)
	g.next_wave()
	g.inv = 0
	g.hurt(false, "test", g.p)
	g.rest_now()
	expect("a lost heart ends the run of clean waves", g.clean_run == 0 and g.clean_waves == 4)
	g.room = 8
	g.next_wave()
	var cash3: int = g.bank
	g.next_wave()
	expect("a hero's first wave 10 pays once", g.bank >= cash3 + g.HERO_PRIZE and g.hero_best[g.hero] == 10)
	g.room = 8
	g.next_wave()
	cash3 = g.bank
	g.next_wave()
	expect("and only once", g.bank < cash3 + g.HERO_PRIZE)
	g.spawned = 0
	g.room = 9
	g.foes.clear()
	for i in 8:
		g.enemy(1, 100 + i * 25, 300, 5)
	var crowned: Array = g.foes.filter(func(o): return o.elite)
	expect("every eighth enemy from wave 8 wears a crown", crowned.size() == 1 and crowned[0].full == 2 * g.foes[0].full)
	var cash4: int = g.bank
	g.harm(crowned[0], crowned[0].h, g.p)
	expect("and pays more", g.bank >= cash4 + 3)
	expect("and its crown flies off", g.crowns.size() == 1)
	expect("with rings in the crown's colour", g.acts.filter(func(o): return o.kind == "ring" and o.col == g.CROWN_INK[crowned[0].rank]).size() >= 2)
	g.tick_chain(1.0)
	expect("then is gone", g.crowns.is_empty())
	g.foes.clear()
	var ranks: Array = []
	for i in 24:
		g.enemy(1, 100 + (i % 8) * 25, 300, 5)
	for o in g.foes:
		if o.elite:
			ranks.append(o.rank)
	expect("an elite notes when it arrived, for its crown pop", g.foes.filter(func(o): return o.elite).all(func(o): return o.born == g.clock))
	expect("each elite kind is explained once a run", g.elites_told.size() == 3 and g.elites_told.has(0) and g.elites_told.has(1) and g.elites_told.has(2))
	expect("elites come in three kinds", ranks.size() == 3 and ranks.has(0) and ranks.has(1) and ranks.has(2))
	var told_life: int = g.life_elites
	g.life_elites = g.ELITE_TIPS_UNTIL
	g.elites_told = []
	g.enemy(1, 210, 300, 5)
	for i in 23:
		g.enemy(1, 100 + (i % 8) * 25, 300, 5)
	expect("veterans are not told about elites again", g.elites_told.is_empty())
	g.life_elites = told_life
	var runner = g.foes.filter(func(o): return o.rank == 1 and o.elite)[0]
	runner.x = 210
	runner.y = 200
	g.acts.clear()
	for i in 30:
		g.clock += 1.0 / 60
		g._patrol(runner, 1.0 / 60)
	expect("a fast elite kicks up dust as it walks", g.acts.filter(func(o): return o.kind == "dust").size() >= 2)
	var piggy = g.foes.filter(func(o): return o.rank == 0 and o.elite)[0]
	g.acts.clear()
	piggy.h = 3
	g.harm(piggy, 1, Core.Pt.new(piggy.x, piggy.y + 60))
	expect("a gold elite rings gold when hit and still standing", piggy.h == 2 and g.acts.any(func(o): return o.kind == "ring" and o.col == g.CROWN_INK[0]))
	var tough = g.foes.filter(func(o): return o.elite and o.rank == 2)[0]
	var tough_h: int = tough.h
	g.harm(tough, 1, Core.Pt.new(tough.x, tough.y + 60))
	expect("a tough elite's shell takes the first hit", tough.h == tough_h and not tough.shell)
	expect("and breaks with a purple ring", g.acts.any(func(o): return o.kind == "ring" and o.col == g.CROWN_INK[2]))
	g.harm(tough, 1, Core.Pt.new(tough.x, tough.y + 60))
	expect("then it gets hurt", tough.h == tough_h - 1)
	g.foes.clear()
	g.spawned = 0
	for i in 16:
		g.enemy(1, 100 + (i % 8) * 25, 300, 5)
	var pair: Array = g.foes.filter(func(o): return o.elite)
	for o in pair:
		o.shell = false
	g.dash = Core.Dash.new()
	for o in pair:
		g.harm(o, o.h, Core.Pt.new(o.x, o.y + 60))
	var cash6: int = g.bank
	var buzz6: int = g.buzzes
	var loud: bool = g.sound
	g.sound = true
	expect("two elites on one dash are counted", g.dash.crowned == 2)
	expect("the run counts its elites", g.run_elites >= 2)
	g._land()
	g.sound = loud
	expect("a sweep gives the phone a short buzz", g.buzzes > buzz6)
	expect("and pay a sweep bonus", g.bank >= cash6 + 2 * g.CROWN_SWEEP and g.dash == null)
	expect("a sweep counts towards its achievement", g.life_sweeps == 1 and g.feat_value("sweeps") == 1)
	g.foes.clear()
	g.combo = {}
	g.combo_sum = {}
	var foes3: Array = []
	for i in 4:
		g.enemy(1, 120 + i * 40, 420, 5)
		foes3.append(g.foes[-1])
	var score3: int = g.score
	for o in foes3:
		g.harm(o, o.h, g.p)
	g.tick_chain(g.WINDOW_TIME + .1)
	expect("a finished combo shows what it earned", g.combo_sum.get("n", 0) == 4 and g.combo_sum.gain == g.score - score3)
	expect("and the run keeps its best", g.sum_best >= g.combo_sum.gain)
	g.rerolls = 1
	g.mode = "play"
	g.rank = 5
	g.stock = 1
	g.choose()
	var first3: Array = g.choices.duplicate()
	expect("the cards can be drawn again once", g.can_reroll())
	g.reroll()
	expect("into three other cards", g.choices.size() == 3 and not g.choices.any(func(i): return first3.has(i)) and not g.can_reroll())
	g.take(g.choices[0])
	var hp5: int = g.hp
	g.hp = 1
	g.mode = "play"
	g.beat_at = 0
	var beats0: int = g.beats
	for i in 30:
		g.step_sound(.1)
	expect("the last heart beats about once a second", g.beats - beats0 == 3)
	g.hp = hp5
	for i in g.levels.size():
		g.levels[i] = 0
	g.levels[0] = 1
	expect("a held augment marks its partner card", g.pair_of(11) == 0 and g.pair_of(2) == -1 and g.pairs_done() == 0)
	g.run_kit = {}
	var plain: int = g.score
	g.add_score(1000)
	plain = g.score - plain
	g.levels[11] = 1
	var score7: int = g.score
	g.add_score(1000)
	expect("a finished pair adds score", g.pairs_done() == 1 and g.score - score7 == roundi(plain * 1.05))
	expect("the pause screen names the pair", "도탄+당구왕" in g.pair_line() and "+5%" in g.pair_line())
	g.levels[0] = 0
	g.levels[11] = 0
	g.high_before = 5000
	g.score = 6000
	g.run_kit = {}
	expect("a higher score than before is a new record", g.new_record())
	g.high_before = 0
	expect("but not on the very first run", not g.new_record())
	g.local_now = func() -> float: return 20000 * 86400.0 + 13 * 3600 + 20 * 60
	expect("the daily card counts down to the next day", g.daily_left() == "새 도전까지 10시간 40분")
	g.local_now = func() -> float: return 20001 * 86400.0 - 30
	expect("down to the last minute", g.daily_left() == "새 도전까지 1분")
	g.sound = true
	var buzz0: int = g.buzzes
	g.buzz(70)
	g.sound = false
	g.buzz(70)
	expect("phones buzz only while sound is on", g.buzzes == buzz0 + 1)
	g.sound = true
	var mday := 20000
	while not g.missions_of(mday).has(1):
		mday += 1
	g.day_now = func() -> int: return mday
	var picks: Array = g.missions_of(mday)
	expect("three different missions a day", picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2] and picks[0] != picks[2] and picks == g.missions_of(mday))
	g.first = false
	g.missions_today()
	var slot: int = picks.find(1)
	var cash5: int = g.bank
	var done5: int = g.run_missions
	for i in 4:
		g.mission("elites", 1)
	expect("the pause screen lists today's missions", g.mission_line().begins_with("오늘의 임무") and g.mission_line().count("/") + g.mission_line().count("완료") >= 3)
	expect("the run counts finished missions", g.run_missions == done5 + 1)
	expect("a mission pays once when done", g.mission_paid[slot] and g.mission_got[slot] == 3 and g.bank == cash5 + g.MISSION_GOLD)
	var cash7: int = g.bank
	g.mission_paid = [true, true, true]
	g.mission_paid[slot] = false
	g.mission_got[slot] = 0
	for i in 3:
		g.mission("elites", 1)
	expect("finishing all three missions pays a bonus", not g.mission_paid.has(false) and g.bank == cash7 + g.MISSION_GOLD + g.MISSION_ALL)
	g.day_now = func() -> int: return mday + 1
	g.missions_today()
	g.go_home()
	g.open_missions()
	expect("the mission window opens and closes", g.mode == "missions")
	g.go_home()
	expect("a new day brings fresh missions", not g.mission_paid.has(true) and g.mission_got == [0, 0, 0])
	g.rage_at = g.ui_time
	var glow0: float = g.rage_glow()
	g.rage_at = g.ui_time - g.RAGE_GLOW
	expect("a raging boss flashes the screen edge, then stops", glow0 > .4 and g.rage_glow() == 0.0)
	g.rage_at = -9.0
	expect("the pause screen sums up the run", "무사 통과 4" in g.run_line() and not "회피" in g.run_line())
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 4
	g.next_wave()
	g.rest_now()
	g.frame(.016)
	expect("the boss fight is timed", g.boss_took >= 0.0 and g.wave_from <= g.clock)
	expect("a beaten boss leaves three chests", g.mode == "pick" and g.choices == [g.CHEST_GOLD, g.CHEST_HEART, g.CHEST_LEVEL])
	var cash2: int = g.bank
	g.take(g.CHEST_GOLD)
	expect("the gold chest pays", g.mode == "rest" and g.bank >= cash2 + 30)
	g.hp = g.cap
	g.open_reward(g.CHEST_HEART)
	expect("the heart chest grows a full bar", g.cap == 6 and g.hp == 6)
	var stock0: int = g.stock
	g.open_reward(g.CHEST_LEVEL)
	expect("the level chest gives one more augment", g.stock == stock0 + 1)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 9
	g.next_wave()
	g.rest_now()
	g.frame(.016)
	expect("the wave bar shows the merchant ahead", g.merchant_ahead(6) and g.merchant_ahead(10) and not g.merchant_ahead(5) and not g.merchant_ahead(11) and g.merchant_ahead(16) and not g.merchant_ahead(3))
	expect("wave 10's boss brings the merchant", g.mode == "pick" and g.choices == [g.CHEST_GOLD, g.MERCH_HEART, g.MERCH_LEVEL])
	g.bank = 50
	g.take(g.MERCH_HEART)
	expect("the merchant will not sell without the gold", g.mode == "pick" and g.bank == 50)
	g.bank = 200
	g.missions_today()
	g.mission_paid = [true, true, true]
	var cap8: int = g.cap
	g.take(g.MERCH_HEART)
	expect("a big heart costs gold and fills every heart", g.mode != "pick" or g.choices[0] >= 0)
	expect("and grows the bar", g.bank == 200 - g.MERCH_HEART_COST and g.cap == cap8 + 1 and g.hp == g.cap)
	var stock8: int = g.stock
	g.bank = 200
	g.open_reward(g.MERCH_LEVEL)
	expect("two augments for gold", g.stock == stock8 + 2 and g.bank == 200 - g.MERCH_LEVEL_COST)
	expect("and the run counts both buys", g.run_buys == 2 and g.feat_value("buys") == 2)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 9
	g.next_wave()
	g.foes.clear()
	g.enemy(4, 210, 300, 2)
	var toybox: Variant = g.foes[0]
	toybox.bomb = true
	expect("the toy box shows its bomb coming", g.boss_next(toybox)[0] == "폭탄")
	toybox.bomb = false
	expect("then its bullets", g.boss_next(toybox)[0] == "탄환")
	toybox.dazed = 1
	expect("and a dizzy boss shows an opening", g.boss_next(toybox)[0] == "빈틈!")
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 4
	var score0: int = g.score
	var life: int = g.hp
	g.hurt(true, "test", g.p)
	expect("a blow mid-dash is a dodge that scores", g.hp == life and g.dodges == 1 and g.score - score0 == g.DODGE_SCORE * 4 * g.run_kit.get("mult", 1.0))
	g.hurt(true, "test", g.p)
	expect("only once a second", g.dodges == 1)
	expect("dodges add up over all runs", g.life_dodges == 1 and g.feat_value("dodges") == 1)
	g.time += 2
	g.hurt(true, "test", null, false, 1.0)
	expect("bullets do not count", g.dodges == 1)
	g.run_kit = {"daily": {"rule": "trick"}}
	g.dash = Core.Dash.new()
	g.dash.kos = 3
	g.finish_dash()
	expect("the trick bonus shows what it pays", g.prize.n == 450)
	g.run_kit = {}
	g.dash = null
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.foes.clear()
	g.portals.clear()
	g.spawn_left = 0
	g.hp = 99
	g.enemy(7, 210, 250, 5)
	g.enemy(1, g.p.x + 30, g.p.y - 20, 5)
	g.enemy(1, 60, 250, 5)
	var frog: Variant = g.foes[0]
	var near_one: Variant = g.foes[1]
	var far_one: Variant = g.foes[2]
	near_one.h = 1
	frog.t = 0
	for i in 200:
		g.frame(.016)
		if near_one.h <= 0:
			break
	expect("a frog's landing hurts the foes it lands on", near_one.h <= 0 and far_one.h > 0)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 3
	g.next_wave()
	var golds: Array = g.foes.filter(func(o): return o.gold)
	expect("a golden teeth comes on wave 4", golds.size() == 1)
	var goldie: Variant = golds[0]
	var far0: float = g.span(goldie, g.p)
	for i in 60:
		g.frame(.016)
	expect("it keeps away from the player, inside the walls", g.span(goldie, g.p) > 150 and goldie.y >= 220 and goldie.y <= 610)
	g.hp = 99
	var kills0: int = g.kills
	for i in 400:
		g.frame(.016)
	expect("and slips away uncaught", not g.foes.has(goldie) and g.kills == kills0)
	g.room = 6
	g.next_wave()
	goldie = g.foes.filter(func(o): return o.gold)[0]
	var cash0: int = g.bank
	g.harm(goldie, 2, g.p)
	expect("catching it pays", g.bank >= cash0 + g.GOLD_PRIZE)
	drop(g)
	g = fresh()
	g.life_kills = 40
	g.life_sweeps = 0
	g.life_buys = 0
	g.best_combo = 1
	g.best = 1
	g.feats_paid = []
	expect("the result screen points to the closest achievement", g.feat_next()[0] == "k50" and g.feat_line() == "다음 업적  첫 사냥  40 / 50")
	g.life_kills = 50
	expect("or to rewards waiting", g.feat_line() == "받을 업적 보상 1개")
	g.life_kills = 0
	expect("boss banners name the boss", g.boss_intro(5)[0] == "태엽 왕" and g.boss_intro(10)[0] == "장난감 상자" and g.boss_intro(13)[0] == "큰 꼬마 기차" and g.boss_intro(8)[1] != "")
	g.hero = 5
	g.start({})
	expect("the elephant starts with six hearts", g.cap == 6 and g.hp == 6)
	g.hero = 7
	g.start({})
	var coins: int = g.bank
	g.pay(4)
	expect("the dump truck carries a quarter more gold", g.bank == coins + 5)
	g.hero = 4
	g.start({})
	g.first = false
	g.foes.clear()
	g.portals.clear()
	g.spawn_left = 0
	g.enemy(1, g.p.x + 60, g.p.y, 3)
	g.enemy(1, g.p.x - 200, g.p.y - 200, 3)
	g.dash = Core.Dash.new()
	g.dash.contacts = 1
	g._land()
	expect("the dinosaur's stomp hits only the close foe", g.foes[0].h <= 0 and g.foes[1].h > 0)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.foes.clear()
	g.portals.clear()
	g.spawn_left = 0
	g.enemy(5, 210, 250, .5)
	var train: Variant = g.foes[0]
	train.h = 1
	g.hp = 99
	var runs := 0
	var dazed_after := false
	var rushing := false
	for i in 500:
		g.frame(.016)
		if train.rush and not rushing:
			runs += 1
		rushing = train.rush != null
		if runs == 2 and not rushing and train.dazed > 0:
			dazed_after = true
	expect("a hurt train runs twice in a row, then stands dazed", runs >= 2 and dazed_after)
	drop(g)
	g = fresh()
	g.start({})
	g.first = false
	g.room = 9
	g.next_wave()
	for i in 80:
		g.frame(.016)
	var box: Variant = null
	for e in g.foes:
		if e.type == 4:
			box = e
	expect("wave 10 brings the toy box", box != null and not box.guard)
	var before: int = g.portals.size()
	g.harm(box, box.h - box.full / 2, Core.Pt.new(box.x, box.y + 60), true)
	expect("half life makes it angry and it spits two teeth", box.rage and g.portals.size() == before + 2)
	g.hp = 99
	var paired := false
	for i in 900:
		g.frame(.016)
		paired = paired or box.echo != null and box.aim != null
	expect("an angry toy box throws bombs in pairs", paired)
	drop(g)
	clear()
	g = fresh()
	g.day_now = func() -> int: return 20800
	var d: Dictionary = g.daily_of(20800)
	expect("the same day gives the same challenge", d == g.daily_of(20800))
	var rules := {}
	for day in range(20000, 20060):
		rules[g.daily_of(day).rule] = true
	expect("every rule comes up", rules.size() == g.DAILY_RULES.size())
	var slow: float = g.delay()
	g.run_kit = {"daily": {"rule": "quick"}}
	expect("the quick rule halves the charge time", is_equal_approx(g.delay(), slow * .5))
	g.run_kit = {"daily": {"rule": "trick"}, "mult": 1.0}
	g.dash = Core.Dash.new()
	g.dash.kos = 3
	var had: int = g.score
	g.finish_dash()
	expect("the trick rule triples the trick bonus", g.score - had == 450)
	g.dash = null
	g.run_kit = {"daily": {"rule": "boss"}, "mult": 1.0}
	expect("the boss rush puts a boss in every wave", g.boss_wave(7) and g.boss_wave(8) and g.guard_wave(7) and not g.guard_wave(8) and g.boss_intro(8, true)[0] == "장난감 상자")
	g.run_kit = {}
	expect("and only in the boss rush", not g.boss_wave(7) and g.boss_wave(10) and g.boss_intro(8)[0] == g.CARD_KING)
	g.run_kit = {}
	g.dash = null
	g.bank = 7
	g.begin_daily()
	expect("the challenge is free and starts on its wave", g.bank == 7 and g.room == d.start and not g.first and g.mode == "play")
	for i in d.goal - d.start:
		g.next_wave()
	expect("reaching the goal pays once", g.bank == 7 + g.DAILY_PRIZE and g.daily_paid)
	g.next_wave()
	expect("and only once", g.bank == 7 + g.DAILY_PRIZE)
	g.score = 500
	g.give_up()
	expect("a daily run stays off the main board", g.board_list().is_empty() and g.board_list(20800).size() == 1 and g.daily_best == 500)
	g.again()
	expect("retry plays the challenge again", g.run_kit.has("daily") and g.room == d.start)
	drop(g)
	g = fresh()
	g.day_now = func() -> int: return 20800
	g.daily_today()
	expect("today's record survives a restart", g.daily_paid and g.daily_best == 500 and g.bank == 7 + g.DAILY_PRIZE)
	g.day_now = func() -> int: return 20801
	g.daily_today()
	expect("a new day opens a new prize", not g.daily_paid and g.daily_best == 0)
	expect("the next day in a row pays more", g.daily_run() == 1 and g.daily_prize() == g.DAILY_PRIZE + g.DAILY_STEP)
	var cash: int = g.bank
	g.begin_daily()
	g.room = g.run_kit.daily.goal - 1
	g.next_wave()
	expect("clearing it makes a streak of two", g.daily_streak == 2 and g.bank == cash + g.DAILY_PRIZE + g.DAILY_STEP)
	g.day_now = func() -> int: return 20803
	g.daily_today()
	expect("a missed day ends the streak", g.daily_run() == 0 and g.daily_prize() == g.DAILY_PRIZE)
	drop(g)
	clear()
	put(SAVE, "{\"bank\":10,\"owned\":[0,1,2,3],\"hero\":0,\"best\":6,\"high\":900}")
	g = fresh()
	expect("an old save starts the counts at zero", g.life_kills == 0 and g.feats_paid.is_empty() and g.feats_ready() == 2)
	g.feat_claim("w5")
	g.feat_claim("w5")
	g.feat_claim("w15")
	expect("a finished achievement pays once, an unfinished one not at all", g.bank == 30 and g.feats_paid == ["w5"])
	g.start({})
	g.first = false
	var foe: Variant = g.foes[0]
	g.harm(foe, foe.h, Core.Pt.new(foe.x - 40, foe.y), true)
	expect("kills and combos count for life", g.life_kills == 1 and g.best_combo >= 1)
	g.life_dodges = 3
	g.hero_best[2] = 14
	g.life_elites = 4
	g.life_sweeps = 2
	g.life_buys = 2
	g.life_chests = 2
	g.best_pairs = 1
	g.mission_day = 777
	g.mission_got = [2, 0, 1]
	g.mission_paid = [false, false, true]
	g.save()
	drop(g)
	g = fresh()
	expect("counts and paid achievements survive a restart", g.life_kills == 1 and g.life_dodges == 3 and g.hero_best[2] == 14 and g.life_elites == 4 and g.life_sweeps == 2 and g.life_buys == 2 and g.life_chests == 2 and g.best_pairs == 1 and g.mission_day == 777 and g.mission_got == [2, 0, 1] and g.mission_paid == [false, false, true] and g.feats_paid == ["w5"] and g.feats_ready() == 3)
	drop(g)
	put(SAVE, "{\"stats\":{\"kills\":-3,\"combo\":\"x\"},\"feats\":[5,null,\"w5\",\"w5\"]}")
	g = fresh()
	expect("broken counts read as zero", g.life_kills == 0 and g.best_combo == 0 and g.feats_paid == ["w5"])
	drop(g)
	clear()
	g = fresh()
	expect("the plain trail is owned and chosen", g.trails_owned == [0] and g.trail_style == 0)
	g.bank = 100
	g.open_shop()
	g.pick_trail(5)
	expect("too expensive trail is refused", g.bank == 100 and g.trail_buying == -1 and g.trail_style == 0)
	g.pick_trail(2)
	expect("first tap on a trail only asks", g.bank == 100 and g.trail_buying == 2)
	g.pick_trail(2)
	g.pick_trail(2)
	expect("second tap buys once and wears it", g.bank == 20 and g.trails_owned == [0, 2] and g.trail_style == 2)
	g.pick_trail(0)
	drop(g)
	g = fresh()
	expect("ten trails to choose from", g.TRAILS.size() == 10 and g.TRAILS[9][0] == "나뭇잎")
	expect("trails survive a restart", g.trails_owned == [0, 2] and g.trail_style == 0 and g.bank == 20)
	drop(g)
	put(SAVE, "{\"trails\":[12,\"x\",3],\"trail\":5}")
	g = fresh()
	expect("unknown or unowned trails are dropped", g.trails_owned == [0, 3] and g.trail_style == 0)
	expect("ten tail styles fit the shop", g.TRAILS.size() == 10 and g.trail_ink(8, 0, "#fff")[0] != g.trail_ink(9, 0, "#fff")[0])
	drop(g)
	clear()
	put(BOARD, "{\"name\":5,\"runs\":[{\"score\":10,\"hero\":77},{\"score\":\"x\"},3,{\"name\":\"가나다라마바사아자차\",\"score\":50,\"wave\":2,\"hero\":1}]}")
	g = fresh()
	expect("bad rows are dropped", g.board_list().size() == 1 and g.board_list()[0].name == "가나다라마바사아")
	drop(g)
	_balance()
	clear()
	print("failed ", failed)
	get_tree().quit(failed)


func _seg(ax: float, ay: float, bx: float, by: float, kind := "", foe: Core.Foe = null) -> Core.Seg:
	var s := Core.Seg.new()
	s.a = Core.Pt.new(ax, ay)
	s.b = Core.Pt.new(bx, by)
	s.d = Core.hypot(bx - ax, by - ay)
	s.kind = kind
	s.foe = foe
	return s


func _foe(g: Node2D, x: float, y: float, h: int, type := 1) -> Core.Foe:
	g.enemy(type, x, y, 5)
	var e: Core.Foe = g.foes[-1]
	e.h = h
	e.full = h
	e.elite = false
	e.shell = false
	return e


## Wave strength, the toned down fire and stars, and the seven newer augments.
func _balance() -> void:
	clear()
	put(SAVE, "{\"aug\":21,\"bank\":7}")
	var g := fresh()
	expect("a newer augment in an old save slot still loads", g.gear_aug == 21 and g.bank == 7)
	drop(g)
	put(SAVE, "{\"aug\":14}")
	g = fresh()
	expect("an old saved augment keeps its meaning", g.gear_aug == 14 and g.AUGMENTS[14] == "불길")
	drop(g)
	clear()
	g = fresh()
	g.start({})
	g.first = false
	var cards := true
	for k in g.LIMIT.size():
		for l in g.LIMIT[k]:
			g.levels[k] = l
			var stats: Array = g._aug_stats(k)
			cards = cards and stats.size() > 0 and stats.all(func(s: Array) -> bool: return s[2] != "" and (l == 0 or s[1] != "" or s[0] in ["불길", "피해", "같은 적", "하트", "회복"]))
			cards = cards and g.AUG_LINES.has(k) and g.ICON_CELLS.has(k) and g.aug_ink(k).begins_with("#") and g.AUGMENTS[k] != ""
		g.levels[k] = 0
	expect("every augment has a name, a line, an icon and real numbers on its card", cards)
	expect("seven new augments sit at the end", g.LIMIT.size() == 22 and g.AUGMENTS.size() == 22 and g.AUGMENTS[15] == "연쇄 번개" and g.AUGMENTS[21] == "생명 수확")
	# The curve
	var at := func(n: int) -> Array:
		g.room = n
		return [g.foe_life(1), g.pace(), g.fury(), g.elite_every(), g.crowd_cap(), g.boss_life(), g.big_life()]
	var w3: Array = at.call(3)
	var w12: Array = at.call(12)
	var w22: Array = at.call(22)
	var w32: Array = at.call(32)
	expect("the first waves stay friendly", w3[0] == 1 and w3[1] == 1.0 and w3[2] == 1.0 and w3[4] == 8)
	expect("enemy life climbs band by band", w3[0] < w12[0] and w12[0] < w22[0] and w22[0] < w32[0])
	expect("enemies walk faster and attack sooner late on", w32[1] > w22[1] and w22[1] > w12[1] and w32[2] < w22[2] and w22[2] < w12[2])
	expect("crowns come more often and the field holds more", w12[3] == 8 and w32[3] < w22[3] and w32[4] > w12[4])
	expect("bosses and big ones get tougher", w32[5] > w22[5] and w22[5] > w12[5] and w32[6] > w12[6])
	g.room = 16
	expect("a new band says what got harder", g.band_line() != "" and g.BANDS.has(13) and g.BANDS.has(31))
	g.room = 12
	# Fire burns each enemy once per pass, not on the dash's own hits, and overlaps do not stack
	g.foes.clear()
	g.levels[14] = 1
	var e := _foe(g, 210, 300, 10)
	var f1 := Core.Fire.new()
	f1.segs = [_seg(100, 300, 320, 300)]
	var f2 := Core.Fire.new()
	f2.segs = [_seg(100, 310, 320, 310)]
	g.fires.clear()
	g.fires.append_array([f1, f2])
	g.time = 5.0
	g._step_puzzles(.016)
	g._step_puzzles(.016)
	expect("two burning paths on one enemy burn once", e.h == 9)
	g.time += g.FIRE_GAP + .05
	g._step_puzzles(.016)
	expect("the second path burns it after the gap", e.h == 8)
	var f3 := Core.Fire.new()
	f3.segs = [_seg(100, 300, 320, 300)]
	f3.hit = {e: true}
	g.fires.clear()
	g.fires.append(f3)
	g.time += 2
	g._step_puzzles(.016)
	expect("a dash's own fire skips what the dash struck", e.h == 8)
	g.fires.clear()
	g.levels[14] = 0
	# Stars: the start and wall bounces share one cap
	g.levels[3] = 2
	g.shots.clear()
	g.dash = Core.Dash.new()
	g.shoot()
	for i in 3:
		g.shoot(1, true)
	expect("homing stars stop at twice their level per dash", g.shots.size() == 4)
	g.shots.clear()
	g.levels[3] = 0
	g.levels[1] = 5
	g.levels[9] = 4
	expect("landing burst hits softer, mirror shots as before", g.star_damage() == 3 and g.mirror_damage() == 5)
	g.levels[1] = 0
	g.levels[9] = 0
	# Chain lightning
	g.foes.clear()
	g.levels[15] = 2
	var a := _foe(g, 210, 300, 1)
	var b := _foe(g, 300, 300, 10)
	var c := _foe(g, 380, 330, 10)
	var far := _foe(g, 380, 600, 10)
	g.dash = Core.Dash.new()
	g.fx.clear()
	g.bash(a, _seg(150, 300, 210, 300, "enemy", a))
	var bolts: int = g.fx.filter(func(o) -> bool: return o.kind == "bolt").size()
	expect("chain lightning jumps from a dash kill", a.h <= 0 and b.h == 10 - g.base_damage() and c.h == 10 - g.base_damage() and far.h == 10 and bolts == 2)
	g.levels[15] = 0
	# Fireworks
	g.foes.clear()
	g.levels[16] = 1
	a = _foe(g, 210, 300, 1)
	b = _foe(g, 260, 300, 10)
	c = _foe(g, 380, 300, 10)
	g.dash = Core.Dash.new()
	g.bash(a, _seg(150, 300, 210, 300, "enemy", a))
	expect("a dash kill bursts on its neighbours only", b.h == 10 - g.pop_damage() and c.h == 10)
	g.levels[16] = 0
	# Split shards
	g.foes.clear()
	g.levels[17] = 1
	a = _foe(g, 210, 300, 10)
	g.shots.clear()
	g.dash = Core.Dash.new()
	g._contact(_seg(150, 300, 210 - 40, 300, "enemy", a))
	var shards: Array = g.shots.filter(func(o) -> bool: return o.own)
	g._contact(_seg(150, 300, 210 - 40, 300, "enemy", a))
	expect("the first hit splits off two shards, once a dash", shards.size() == 2 and g.shots.size() == 2 and g.dash.split)
	g.shots.clear()
	g.levels[17] = 0
	# Shield break
	g.foes.clear()
	g.levels[19] = 1
	var tough := _foe(g, 210, 300, 6)
	tough.shell = true
	g.harm(tough, 1, Core.Pt.new(210, 360))
	expect("shield break goes through a shell", not tough.shell and tough.h == 5)
	var claw := _foe(g, 210, 450, 6, 6)
	claw.angle = PI / 2
	g.dash = Core.Dash.new()
	g.p = Core.Pt.new(210, 480)
	var bounce := _seg(210, 560, 210, 480, "shield", claw)
	bounce.ny = 1
	g._bounce(bounce)
	expect("shield break hurts through a shield it bounces off", claw.h == 5 and not g.breaking)
	g.levels[19] = 0
	g.harm(claw, 1, Core.Pt.new(210, 520))
	expect("without it the shield still blocks", claw.h == 5)
	# Combo engine
	g.levels[20] = 1
	g.combo = {"n": 12, "left": 1.0}
	var two: int = g.combo_bonus()
	g.combo = {"n": 30, "left": 1.0}
	var capped: int = g.combo_bonus()
	g.levels[20] = 2
	var four: int = g.combo_bonus()
	g.combo = {"n": 30, "left": 0.0}
	expect("combo engine adds a point every five, up to its cap", two == 2 and capped == 2 and four == 4 and g.combo_bonus() == 0)
	g.combo = {}
	g.levels[20] = 0
	# Reaping and greed
	g.levels[21] = 1
	g.hp = g.cap - 1
	g.dash = Core.Dash.new()
	g.dash.kos = 5
	g._land()
	expect("five kills on one dash give back a heart", g.hp == g.cap)
	g.levels[21] = 0
	g.run_kit = {}
	var cap0: int = g.cap
	g.mode = "play"
	g.choose()
	g.choices = [18]
	g.mode = "pick"
	g.stock = 1
	g.take(18)
	var bank0: int = g.bank
	g.gold_part = 0
	g.pay(10)
	expect("greed costs a heart and pays more gold", g.cap == cap0 - 1 and g.hp <= g.cap and g.bank - bank0 == 16)
	drop(g)
	g = fresh()
	g.start({"aug": 18})
	expect("greed held from the start costs its heart too", g.cap == 4 and g.hp == 4)
	drop(g)
