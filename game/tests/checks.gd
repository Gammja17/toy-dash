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


func fresh() -> Node2D:
	var game: Node2D = load("res://tests/replay.gd").new()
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
	g.save()
	drop(g)
	g = fresh()
	expect("counts and paid achievements survive a restart", g.life_kills == 1 and g.feats_paid == ["w5"] and g.feats_ready() == 1)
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
	expect("trails survive a restart", g.trails_owned == [0, 2] and g.trail_style == 0 and g.bank == 20)
	drop(g)
	put(SAVE, "{\"trails\":[9,\"x\",3],\"trail\":5}")
	g = fresh()
	expect("unknown or unowned trails are dropped", g.trails_owned == [0, 3] and g.trail_style == 0)
	drop(g)
	clear()
	put(BOARD, "{\"name\":5,\"runs\":[{\"score\":10,\"hero\":77},{\"score\":\"x\"},3,{\"name\":\"가나다라마바사아자차\",\"score\":50,\"wave\":2,\"hero\":1}]}")
	g = fresh()
	expect("bad rows are dropped", g.board_list().size() == 1 and g.board_list()[0].name == "가나다라마바사아")
	drop(g)
	clear()
	print("failed ", failed)
	get_tree().quit(failed)
