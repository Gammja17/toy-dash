extends Window
## Sliders for the cartoon light, in a window of its own beside the game. Only in debug builds on a computer.
## Open it with F1 or 툰조절.bat. 저장 writes art/toon.json, which the game reads at the start.

const ROWS := {
	"toy": [
		["border", "그늘 넓이", 0.0, .95], ["deep", "그늘 진하기", 0.0, 1.0], ["soft", "그늘 경계 번짐", .005, .4],
		["glow", "밝은 면 밝기", 0.0, .5], ["colour", "색 선명하기", .4, 1.8],
		["line", "테두리 두께", 0.0, 12.0], ["own", "테두리에 몸 색 섞기", 0.0, 1.0], ["dark", "테두리 어둡기", 0.0, 1.0], ["inner", "안쪽 선", 0.0, 1.0]],
	"map": [
		["border", "그늘 넓이", 0.0, .95], ["deep", "그늘 진하기", 0.0, 1.0], ["soft", "그늘 경계 번짐", .005, .4],
		["glow", "밝은 면 밝기", 0.0, .5], ["colour", "색 선명하기", .4, 1.8]]}
const COLOURS := {"toy": [["shade", "그늘 색"], ["ink", "섞지 않을 때 테두리 색"]], "map": [["shade", "그늘 색"]]}

## The values the game came with, for the 처음 값 button.
const FIRST := {
	"toy": {"border": .34, "soft": .02, "shade": "#9980bf", "deep": .8, "glow": .1, "colour": 1.0, "line": 5.0, "own": 1.0, "dark": .62, "ink": "#261c33", "inner": .8},
	"map": {"border": .42, "soft": .02, "shade": "#8673b8", "deep": .8, "glow": .06, "colour": 1.0}}

var game: Node
var note: Label
var controls := []
var hero_before := -1


func _init(owner_game: Node) -> void:
	game = owner_game
	title = "툰 조절"
	size = Vector2i(430, 660)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_requested.connect(shut)


func _ready() -> void:
	var look := Theme.new()
	look.default_font = game.pen.font
	look.default_font_size = 17
	for pair: Array in [["normal", "#2f5a4f"], ["hover", "#3b7062"], ["pressed", "#24463d"]]:
		var face := StyleBoxFlat.new()
		face.bg_color = Color.html(pair[1])
		face.set_corner_radius_all(9)
		face.set_content_margin_all(9)
		look.set_stylebox(pair[0], "Button", face)
	theme = look
	var back := Panel.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var edge := MarginContainer.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 14)
	add_child(edge)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	edge.add_child(all)
	var top := HBoxContainer.new()
	all.add_child(top)
	_button(top, "이전", func() -> void: _turn(-1))
	_button(top, "다음 캐릭터", func() -> void: _turn(1))
	var still := CheckButton.new()
	still.text = "화면 멈춤"
	still.toggled.connect(func(on: bool) -> void: get_tree().paused = on)
	top.add_child(still)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(tabs)
	for kind: String in ROWS:
		var list := VBoxContainer.new()
		list.name = "캐릭터" if kind == "toy" else "맵과 벽"
		list.add_theme_constant_override("separation", 4)
		tabs.add_child(list)
		for row: Array in ROWS[kind]:
			_slider(list, kind, row)
		for row: Array in COLOURS[kind]:
			_colour(list, kind, row)
	var foot := HBoxContainer.new()
	all.add_child(foot)
	_button(foot, "저장", _save)
	_button(foot, "처음 값", func() -> void:
		game.looks = FIRST.duplicate(true)
		game.apply_toon()
		_refresh("처음 값이에요. 저장을 눌러야 남아요"))
	_button(foot, "저장한 값", func() -> void:
		game.read_toon()
		_refresh("저장한 값을 불러왔어요"))
	note = Label.new()
	note.text = "바꾸면 게임에 바로 보여요"
	all.add_child(note)


func _button(into: Control, label: String, run: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(run)
	into.add_child(b)


func _slider(into: Control, kind: String, row: Array) -> void:
	var line := HBoxContainer.new()
	into.add_child(line)
	var name_tag := Label.new()
	name_tag.text = row[1]
	name_tag.custom_minimum_size.x = 158
	line.add_child(name_tag)
	var bar := HSlider.new()
	bar.min_value = row[2]
	bar.max_value = row[3]
	bar.step = .005
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 34
	line.add_child(bar)
	var value := Label.new()
	value.custom_minimum_size.x = 48
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	var fill := func() -> void:
		bar.set_value_no_signal(game.looks[kind][row[0]])
		value.text = "%.2f" % bar.value
	bar.value_changed.connect(func(v: float) -> void:
		value.text = "%.2f" % v
		_change(kind, row[0], v))
	controls.append(fill)
	fill.call()


func _colour(into: Control, kind: String, row: Array) -> void:
	var line := HBoxContainer.new()
	into.add_child(line)
	var name_tag := Label.new()
	name_tag.text = row[1]
	name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_tag)
	var pick := ColorPickerButton.new()
	pick.edit_alpha = false
	pick.custom_minimum_size = Vector2(96, 34)
	line.add_child(pick)
	pick.color_changed.connect(func(c: Color) -> void: _change(kind, row[0], "#" + c.to_html(false)))
	var fill := func() -> void: pick.color = Color.html(game.looks[kind][row[0]])
	controls.append(fill)
	fill.call()


func _change(kind: String, key: String, value: Variant) -> void:
	game.looks[kind][key] = value
	game.apply_toon()
	note.text = "아직 저장하지 않았어요"


func _refresh(text: String) -> void:
	for fill: Callable in controls:
		fill.call()
	note.text = text


func _save() -> void:
	note.text = "저장했어요" if game.write_toon() else "저장하지 못했어요"


## Only for a look. The chosen toy comes back when the window closes.
func _turn(step: int) -> void:
	if hero_before < 0:
		hero_before = game.hero
	game.hero = posmod(game.hero + step, game.CAST.size())


func open() -> void:
	var main := get_tree().root
	var desk := DisplayServer.screen_get_usable_rect(main.current_screen)
	var at := main.position + Vector2i(main.size.x + 14, 0)
	position = at.clamp(desk.position + Vector2i(8, 32), desk.end - size - Vector2i(8, 8))
	show()


func shut() -> void:
	get_tree().paused = false
	if hero_before >= 0:
		game.hero = hero_before
		hero_before = -1
	hide()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		shut()
