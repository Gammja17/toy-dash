extends SceneTree
## Cloud save merging and the offline no-ops of online.gd.
## Run: godot --headless --path . -s res://tests/online_checks.gd

const Online := preload("res://src/online.gd")
var failed := 0


func expect(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
	print("ok    " if ok else "FAIL  ", what)


func _init() -> void:
	var phone := {"bank": 50.0, "dia": 3.0, "best": 12.0, "high": 900.0, "owned": [0.0, 2.0], "hero": 2.0, "heroes": [5.0, 0.0, 12.0],
		"stats": {"kills": 300.0, "bosses": 2.0}, "feats": ["a"], "capsule": {"pity": 4.0, "draws": 10.0}, "sound": false}
	var pc := {"bank": 400.0, "dia": 0.0, "best": 8.0, "high": 1500.0, "owned": [0.0, 1.0], "hero": 1.0, "heroes": [9.0, 7.0],
		"stats": {"kills": 120.0, "dodges": 5.0}, "feats": ["b"], "capsule": {"pity": 1.0, "draws": 3.0}, "sound": true}
	var m := Online.merge(phone, pc, true, false)
	expect("newer side keeps its money and hero", m.bank == 400.0 and m.dia == 0.0 and m.hero == 1.0 and m.sound == true)
	expect("records take the best", m.best == 12.0 and m.high == 1500.0)
	expect("owned things join", m.owned.has(1.0) and m.owned.has(2.0) and m.feats.size() == 2)
	expect("hero waves take the best each", m.heroes == [9.0, 7.0, 12.0])
	expect("lifetime counts take the best", m.stats.kills == 300.0 and m.stats.dodges == 5.0 and m.stats.bosses == 2.0)
	expect("draw count takes the best, pity follows the newer", m.capsule.draws == 10.0 and m.capsule.pity == 1.0)
	var first := Online.merge(phone, pc, true, true)
	expect("first link keeps the larger money", first.bank == 400.0 and first.dia == 3.0)
	expect("an empty side takes the other", Online.merge({}, pc, false, false) == pc and Online.merge(phone, {}, true, false) == phone)
	expect("inputs untouched", phone.owned.size() == 2 and pc.owned.size() == 2)
	var o := Online.new()
	o.log_event("run_start", {"hero": 0})
	o.save_cloud({"bank": 1})
	o.send_feedback(5, "hi")
	o.sign_in_google()
	o.tick(1.0)
	expect("offline calls do nothing", not o.ready and not o.signed_in and o.runs == 0)
	print("online checks: %d failed" % failed)
	quit(1 if failed else 0)
