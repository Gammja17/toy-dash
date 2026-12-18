extends "res://tests/replay.gd"
## The replay bot without its top-up of hearts, for tests/heroes.gd. Everything else is the replay bot's own play.


func _auto(i: int) -> void:
	# The replay bot refills hearts below 3 every 200 frames. Undo exactly that, so a run ends where the hero falls.
	var keep := hp
	var topped := i % 200 == 0
	super(i)
	if topped and keep > 0 and keep < 3 and hp == cap:
		hp = keep
