extends Node
## godot --headless --path . res://tests/twists.tscn -- out.jsonl seeds [twists]
## Twist balance probe, one JSON line per try: the replay bot plays chapter 2 (waves 6 to 10) under one twist
## ("none" for none), with the cards a run would have by wave 6, healed every frame. hurts counts the hearts it
## would have lost, secs the fight time, coins and kills what it earned, rank the level it reached.

const TWISTS := ["none", "gold", "giant", "quick", "pop", "fog", "stars", "crowns", "bank"]
const FRAME_CAP := 60 * 60 * 8


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds: Array = Array(args[1].split(",")).map(func(s: String) -> int: return int(s))
	var which: Array = Array(args[2].split(",")) if args.size() > 2 else TWISTS
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	for s: int in seeds:
		for id: String in which:
			f.store_line(JSON.stringify(_chapter(id, s)))
			f.flush()
	f.close()
	get_tree().quit()


func _chapter(id: String, s: int) -> Dictionary:
	var g: Node2D = load("res://tests/bosses_bot.gd").new()
	g.prepare({"seed": s * 131 + 7})
	add_child(g)
	g.hero = 0
	g.start({})
	g.first = false
	g.bank = 0
	g.fixed = false
	g.room = 5
	g.rank = 4
	g.stock = 4
	g.twist = -1
	for i in g.TWISTS.size():
		if g.TWISTS[i][0] == id:
			g.twist = i
	g.twist_ch = 2 if g.twist >= 0 else 0
	g.next_wave()
	var t0: float = g.time
	var frames := 0
	while frames < FRAME_CAP and g.room <= 10 and not (g.room == 10 and g.mode == "rest"):
		g.play(1, true, null, null)
		g.hp = g.cap
		frames += 1
	var row := {"twist": id, "seed": s, "hurts": g.hurts, "secs": snappedf(g.time - t0, .1), "coins": g.earned, "kills": g.kills, "rank": g.rank, "elites": g.run_elites, "done": g.room >= 10 and g.mode == "rest" or g.room > 10}
	DirAccess.remove_absolute(g.save_path)
	DirAccess.remove_absolute(g.board_path)
	g.queue_free()
	return row
