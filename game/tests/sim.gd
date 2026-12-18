extends Node
## godot --headless --path . res://tests/sim.tscn -- out.jsonl [build]
## Balance probe. Plays single waves with fixed builds and seeds, one JSON line per wave:
## field seconds, dashes, hearts lost (the bot is healed every frame), enemy life brought in, damage by source.

const BUILDS := {
	"none": {},
	"fire": {14: 1},
	"fire_dash": {14: 1, 7: 4, 8: 1, 2: 4},
	"new": {15: 3, 16: 2, 17: 2, 19: 2, 20: 2, 21: 2, 7: 4},
	"full": {1: 5, 2: 4, 3: 5, 5: 2, 7: 4, 8: 1, 9: 4, 10: 3, 11: 1, 12: 1, 13: 1, 14: 1},
}
const WAVES := [2, 4, 7, 9, 12, 14, 17, 19, 22, 24, 27, 29, 32, 34]
const SEEDS := [3, 11]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var only: String = args[1] if args.size() > 1 else ""
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	var n := 0
	for b: String in BUILDS:
		if only and b != only:
			continue
		for w: int in WAVES:
			for s: int in SEEDS:
				f.store_line(JSON.stringify(_one(b, BUILDS[b], w, s)))
				f.flush()
				n += 1
	f.close()
	print("rows ", n)
	get_tree().quit()


func _one(name: String, build: Dictionary, wave: int, s: int) -> Dictionary:
	var g: Node2D = load("res://tests/sim_game.gd").new()
	g.prepare({"seed": s * 100 + wave})
	add_child(g)
	g.hero = 0
	g.start({})
	for k: int in build:
		g.levels[k] = build[k]
	g.room = wave - 1
	g.rank = floori(g.room * .8)
	g.first = false
	g.bank = 0
	g.next_wave()
	var start_t: float = g.time
	var frames := 0
	while g.room == wave and g.mode in ["play", "rest", "pick"] and frames < 3600:
		g.play(1, true, null, null)
		if g.mode == "rest":
			break
		g.hp = g.cap
		frames += 1
	var row := {"build": name, "wave": wave, "seed": s, "secs": snappedf(g.time - start_t, .01), "dashes": g.dashes, "hurts": g.hurts,
		"life": g.life_in, "dealt": g.dealt, "done": g.mode == "rest", "rank": g.rank}
	DirAccess.remove_absolute(g.save_path)
	DirAccess.remove_absolute(g.board_path)
	g.queue_free()
	return row
