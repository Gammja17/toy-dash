extends "res://tests/sim_game.gd"
## The balance probe's player for tests/bosses.gd: the replay bot, counting hurts. With topup off it never
## gets the replay bot's refill of hearts, so a whole run ends where it falls.

var topup := true


func _auto(i: int) -> void:
	var keep := hp
	var topped := i % 200 == 0
	super(i)
	if not topup and topped and keep > 0 and keep < 3 and hp == cap:
		hp = keep
