extends Node
## godot --headless --path . res://tests/heroes.tscn -- out.jsonl hero seeds [waves]
## Hero balance probe: the replay bot plays whole runs from wave 1 with one hero and is never healed, so the
## wave it dies on says how far that hero carries the same play. It picks level-up cards like the replay bot.
## One JSON line per run. Example: -- out.jsonl 4 1,2,3,4,5,6 40

const FRAME_CAP := 60 * 60 * 20


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var hero := int(args[1])
	var seeds: Array = Array(args[2].split(",")).map(func(s: String) -> int: return int(s))
	var top: int = int(args[3]) if args.size() > 3 else 40
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	for s: int in seeds:
		f.store_line(JSON.stringify(_one(hero, s, top)))
		f.flush()
	f.close()
	get_tree().quit()


func _one(hero: int, s: int, top: int) -> Dictionary:
	var g: Node2D = load("res://tests/heroes_bot.gd").new()
	g.prepare({"seed": s * 7919 + hero})
	add_child(g)
	g.hero = hero
	g.start({})
	g.first = false
	g.bank = 0
	var frames := 0
	var hurt_at: Array = []
	var last_hp: int = g.hp
	while g.mode in ["play", "rest", "pick"] and g.room <= top and frames < FRAME_CAP:
		g.play(1, true, null, null)
		if g.hp < last_hp:
			hurt_at.append(g.room)
		last_hp = g.hp
		frames += 1
	var row := {"hero": hero, "seed": s, "wave": g.room, "score": g.score, "kills": g.kills, "secs": snappedf(g.time, .1),
		"hurts": hurt_at.size(), "cleared": g.room > top, "mode": g.mode}
	DirAccess.remove_absolute(g.save_path)
	DirAccess.remove_absolute(g.board_path)
	g.queue_free()
	return row
