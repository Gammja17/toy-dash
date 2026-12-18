extends "res://tests/replay.gd"
## Balance probe: the replay bot plays one wave with a fixed build and counts what it took.

var src := "dash"
var dealt := {}
var hurts := 0
var dashes := 0
var life_in := 0
var fixed := true


func harm(e: Foe, n: int, source: Pt, direct := false) -> void:
	var before := e.h if e.h > 0 else 0
	super(e, n, source, direct)
	var k := "dash" if direct else src
	dealt[k] = dealt.get(k, 0) + maxi(0, before - maxi(0, e.h))


func hurt(moving: bool, why := "알 수 없는 공격", src_at: Pt = null, poison := false, angle := NONE) -> void:
	var had := hp
	super(moving, why, src_at, poison, angle)
	if hp < had:
		hurts += 1


func _step_puzzles(dt: float) -> void:
	src = "fire"
	super(dt)
	src = "other"


func _land() -> void:
	src = "land"
	super()
	src = "other"


func _step_shots(dt: float, moving: bool) -> void:
	src = "shot"
	super(dt, moving)
	src = "other"


func enemy(type: int, x: float, y: float, t: float, mini := false, plain := false) -> void:
	var had := foes.size()
	super(type, x, y, t, mini, plain)
	for e: Foe in foes.slice(had):
		life_in += e.h


func choose(chained := false) -> void:
	if fixed:
		stock = 0
		return
	super(chained)


func touch_up(id: int, at: Pt) -> void:
	var had := dash
	super(id, at)
	if had == null and dash != null:
		dashes += 1
