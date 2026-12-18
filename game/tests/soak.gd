extends "res://tests/replay.gd"
## Long run soak: the lobby warms up as on a phone, then the replay bot plays wave 1 to LAST with the hero kept alive.
## Every wave prints texture memory, object and resource counts, the longest frame and any picture read while a
## wave is being fought. Run it windowed, headless does not make real textures:
## godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --disable-vsync res://tests/soak.tscn -- [last wave]

const LAST := 32
## The lobby lasts this many frames, at least until its warm list is read.
const LOBBY_FRAMES := 600
const BOOKS := ["mob_sheets", "vfx_sheets", "extra_sheets", "tg_sheets", "prop_sheets", "toy_sheets", "toy_faces", "arenas",
	"toons", "rail_sheets", "edge_looks", "kit_parts", "cap_icons", "reveal_tex"]

var _n := 0
var _last := LAST
var _began := false
var _t := 0
var _wave := -1
var _long := 0.0
var _long_at := ""
var _work := 0.0
var _peak := 0.0
var _counts := {}
var _keys := {}
var _play_loads: Array = []
var _rest_loads: Array = []
var _play_frames := 0
var _rows: Array = []
var _top := 0.0
var _pause_at := 0
var _home_at := 0
var _top_n := 0
var _top_dump := ""
## sharp=2.6 on the command line draws text as sharp as a phone of that many screen pixels per game pixel.
var _sharp := 0.0
var _lobby_done := 0
var _msdf := 0
## Frame gaps by what the frame showed: [frames, over 20 ms, over 33 ms, worst, worst where].
var _gaps := {}
var _prev_at := "lobby"
var _seen_glyphs := {}
var _read_totals := {"play": 0, "rest": 0}
var _read_frames := {}
var _heavy_frames := {}


func _ready() -> void:
	super()
	var args := OS.get_cmdline_user_args()
	if args.size() and args[0].is_valid_int():
		_last = int(args[0])
	for a: String in args:
		if a.begins_with("sharp="):
			_sharp = float(a.trim_prefix("sharp="))
			pen.sharp = _sharp
	for book: String in BOOKS:
		if book in self:
			_keys[book] = (get(book) as Dictionary).keys()
	# nothreads: read every picture on the main thread, as the single threaded web build does.
	if args.has("nothreads") and "load_threads" in self:
		set("load_threads", false)
	print("SOAK threads feature %s, load_threads %s" % [OS.has_feature("threads"), get("load_threads")])


## Counts a frame gap against what the frame before showed.
func _gap(bucket: String, gap: float, where: String) -> void:
	var row: Array = _gaps.get(bucket, [0, 0, 0, 0.0, ""])
	row[0] += 1
	if gap > 20:
		row[1] += 1
	if gap > 33:
		row[2] += 1
	if gap > row[3]:
		row[3] = gap
		row[4] = where
	_gaps[bucket] = row


func _gap_report() -> String:
	var out := "GAPS (ms between frames, by what the frame before showed)"
	var all := [0, 0, 0, 0.0, ""]
	for bucket: String in ["lobby", "play", "rest", "pick", "other"]:
		if not _gaps.has(bucket):
			continue
		var row: Array = _gaps[bucket]
		out += "\n   %-6s frames %6d  >20ms %3d  >33ms %3d  worst %.1f (%s)" % [bucket, row[0], row[1], row[2], row[3], row[4]]
		if bucket != "lobby":
			for i in 3:
				all[i] += row[i]
			if row[3] > all[3]:
				all[3] = row[3]
				all[4] = bucket + " " + row[4]
	out += "\n   run    frames %6d  >20ms %3d  >33ms %3d  worst %.1f (%s)" % all
	out += "\n   reads during play %d, during rest/pick %d" % [_read_totals.play, _read_totals.rest]
	out += "\n   frames that read, by what the player did: %s; of them over 20 ms work: %s" % [_read_frames, _heavy_frames]
	return out


## The characters of distance field glyphs made since the last call.
func _new_glyph_chars() -> String:
	var out := ""
	var f := pen.get("big") as FontFile
	if not f:
		return out
	var faces: Array = [f] + Array(f.fallbacks)
	for fi in faces.size():
		var file := faces[fi] as FontFile
		if not file:
			continue
		for c in file.get_cache_count():
			for size: Vector2i in file.get_size_cache_list(c):
				for g: int in file.get_glyph_list(c, size):
					var key := "%d/%d/%d/%d" % [fi, c, size.x, g]
					if _seen_glyphs.has(key):
						continue
					_seen_glyphs[key] = true
					var ch := file.get_char_from_glyph_index(size.x, g)
					out += char(ch) if ch > 0 else "#%d" % g
	return out


func _place() -> void:
	super()
	if _sharp > 0:
		pen.sharp = _sharp


## Glyphs in the distance field atlas of the big text font, if there is one.
func _msdf_glyphs() -> int:
	var f := pen.get("big") as FontFile
	if not f:
		return 0
	var n := 0
	for c in f.get_cache_count():
		for size: Vector2i in f.get_size_cache_list(c):
			n += f.get_glyph_list(c, size).size()
	return n


func _mb() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6


## Pictures read since the last call, as "book/key".
func _new_reads() -> Array:
	var out := []
	for book: String in _keys:
		var now: Dictionary = get(book)
		var was: Array = _keys[book]
		for key: Variant in now.keys():
			if not was.has(key):
				out.append("%s/%s" % [book.trim_suffix("_sheets").trim_suffix("s"), key])
		_keys[book] = now.keys()
	return out


func _process(_delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var gap := (t0 - _t) / 1000.0 if _t else 0.0
	_t = t0
	_parts = {}
	_n += 1
	var was_mode := mode
	if not _began:
		# The lobby, as a phone shows it while the warm list is read one picture a frame.
		virtual += 16
		frame(.016)
		warm_step()
		_new_reads()
		if _n > 2:
			_gap("lobby", gap, "")
		if _lobby_done == 0 and warm_queued and warm_list.is_empty() and not get("warm_job"):
			_lobby_done = _n
		# Every run leaves the lobby on the same frame, so the bot (which keys on frame numbers) plays the same run.
		if _lobby_done and _n >= LOBBY_FRAMES:
			print("SOAK lobby list read by frame %d" % _lobby_done)
			print(_dump("lobby"))
			print("SOAK lobby  tex %.1f MB  objects %d  resources %d  frames %d" % [_mb(), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), _n])
			_began = true
			hero = 0
			start({})
			_wave = room
			_new_reads()
			_new_glyph_chars()
		return
	if hp > 0:
		hp = cap
	_auto(_n)
	virtual += 16
	frame(.016)
	warm_step()
	var work := (Time.get_ticks_usec() - t0) / 1000.0
	# What the test itself does from here on (reads, dumps, prints) is left out of the next gap.
	var t1 := Time.get_ticks_usec()
	var reads := _new_reads()
	var made := _msdf_glyphs() - _msdf
	if made > 0:
		_msdf += made
		print("   MSDF wave %d %s +%d glyphs (%d) %s, frame work %.1f ms" % [room, was_mode if was_mode == mode else was_mode + ">" + mode, made, _msdf, _new_glyph_chars(), (Time.get_ticks_usec() - t0) / 1000.0])
	var at := was_mode if was_mode == mode else was_mode + ">" + mode
	# The gap that ends here is the last frame's work and drawing.
	_gap(_prev_at if _prev_at in ["play", "rest", "pick"] else "other", gap, "wave %d %s" % [room, _prev_at])
	if gap > 25:
		print("   GAP wave %d %s %.1f ms (frame before)" % [room, _prev_at, gap])
	_prev_at = at
	if reads.size():
		(_play_loads if at == "play" else _rest_loads).append_array(reads.map(func(r: String) -> String: return "%s[%s %.0fms]" % [r, at, work]))
		_read_totals["play" if at == "play" else "rest"] += reads.size()
		# Frames that read a picture, by what the player was doing in them.
		var doing := "aiming" if drag else "dashing" if dash else "cards coming in" if mode == "pick" and ui_time - reveal < .45 else "idle"
		_read_frames[doing] = _read_frames.get(doing, 0) + 1
		if work > 20:
			_heavy_frames[doing] = _heavy_frames.get(doing, 0) + 1
	if work > 25 and _n > 5:
		print("   HITCH wave %d %s %.1f ms %s %s" % [room, at, work, _parts_text(), " ".join(reads)])
	if _mb() > _top + 1 and _n - _top_n > 200:
		_top = _mb()
		_top_n = _n
		_top_dump = _dump("peak wave %d %s" % [room, at])
	if was_mode == "play":
		_play_frames += 1
	# Skip the very first frames of a wave (the start's own reads are counted as rest).
	if gap > _long:
		_long = gap
		_long_at = was_mode
	_work = maxf(_work, work)
	_peak = maxf(_peak, _mb())
	if room != _wave:
		_report()
		_wave = room
		print("   FONTS at start of wave %d: %s" % [room, _fonts()])
		if room == 31:
			print(_dump("start of wave 31"))
	# A pause in the middle of a late wave: the pause screen reads the menu toy, the fight lets it go again.
	if room == 21 and mode == "play" and _pause_at == 0 and _play_frames > 300 and not drag and not dash:
		_pause_at = _n
		pause()
		print("   PAUSE in wave 21: tex %.1f" % _mb())
	if _pause_at and _n == _pause_at + 30:
		print("   PAUSE screen: tex %.1f, menu toy held %s" % [_mb(), toy_sheets.has(CAST[hero][1] + "_menu")])
		_resume()
		print("   RESUMED: menu toy held %s" % toy_sheets.has(CAST[hero][1] + "_menu"))
	if _home_at == 0 and (room > _last or mode in ["lost"] or _n > 400000):
		_report()
		print("SOAK done wave %d mode %s frames %d" % [room, mode, _n])
		for r: String in _rows:
			print(r)
		print(_gap_report())
		print(_top_dump)
		# Back to the lobby: the run's pictures go and the lobby's come back.
		_home_at = _n
		t1 = Time.get_ticks_usec()
		go_home()
	if _home_at and _n == _home_at + 240:
		print(_dump("lobby after the run"))
		get_tree().quit()
	_t += Time.get_ticks_usec() - t1


func _report() -> void:
	var row := "WAVE %2d %s  tex %.1f peak %.1f MB  obj %d res %d  long %.1f ms (%s) work %.1f ms  play %d f  mobs %d toons %d" % [
		_wave, ("boss " + boss_kind(_wave)) if boss_wave(_wave) else "     ", _mb(), _peak,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		_long, _long_at, _work, _play_frames, mob_sheets.size(), toons.size()]
	print(row)
	if _play_loads.size():
		print("   PLAY reads: ", " ".join(_play_loads))
	if _rest_loads.size():
		print("   rest reads: ", " ".join(_rest_loads))
	_rows.append(row)
	_long = 0
	_work = 0
	_peak = 0
	_play_loads = []
	_rest_loads = []
	_play_frames = 0


## Every texture the game holds (script variables, their dictionaries and arrays, and toon materials' light),
## biggest first, folded by folder. Counts 4 bytes a texel like the renderer does for these sheets.
func _dump(title: String) -> String:
	var seen := {}
	for prop: Dictionary in get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_gather(get(prop.name), seen, 0)
	var by := {}
	var total := 0
	var list: Array = seen.values()
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for o: Array in list:
		var folder: String = (o[0] as String).get_base_dir()
		by[folder] = by.get(folder, 0) + o[1]
		total += o[1]
	var out := "DUMP %s: %d textures, %.1f MB held by the game (renderer %.1f MB), fonts %s" % [title, list.size(), total / 1e6, _mb(), _fonts()]
	# Sheets still alive (in the resource cache) that no script variable holds.
	var held := {}
	for o: Array in list:
		held[o[0]] = true
	var loose := []
	var loose_bytes := 0
	for path: String in _art_paths("res://art"):
		if ResourceLoader.has_cached(path) and not held.has(path):
			var t: Texture2D = load(path)
			loose_bytes += t.get_width() * t.get_height() * 4
			loose.append("%s %.1f" % [path.trim_prefix("res://art/"), t.get_width() * t.get_height() * 4 / 1e6])
	out += "\n   loose %.1f MB: %s" % [loose_bytes / 1e6, " ".join(loose)]
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
	for k: String in keys:
		out += "\n   %6.1f  %s" % [by[k] / 1e6, k]
	for o: Array in list.slice(0, 40):
		out += "\n      %5.1f  %s" % [o[1] / 1e6, (o[0] as String).get_file()]
	return out


func _gather(v: Variant, seen: Dictionary, depth: int) -> void:
	if depth > 3:
		return
	if v is Texture2D:
		var t: Texture2D = v
		if t is CanvasTexture:
			_gather((t as CanvasTexture).diffuse_texture, seen, depth + 1)
		elif not seen.has(t.get_instance_id()):
			var path := t.resource_path
			# UI pictures, faces and the menu light keep mipmaps (see tools/lossy_art.cjs): a third more.
			var mips := path.begins_with("res://art/ui/") and not path.begins_with("res://art/ui/capsule/") or "_face." in path or "_menu_light." in path
			seen[t.get_instance_id()] = [path if path else t.get_class(), t.get_width() * t.get_height() * (16 if mips else 12) / 3]
	elif v is ShaderMaterial:
		for key in ["guide"]:
			_gather((v as ShaderMaterial).get_shader_parameter(key), seen, depth + 1)
	elif v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			_gather(x, seen, depth + 1)
	elif v is Array:
		for x: Variant in v:
			if x is Object or x is Array or x is Dictionary:
				_gather(x, seen, depth + 1)


## Texture pages of the fonts' glyph caches: MB, pages, sizes.
func _fonts() -> String:
	var bytes := 0
	var pages := 0
	var sizes := 0
	var mips := 0
	var list := []
	var faces: Array = [pen.font] + Array(pen.font.fallbacks)
	if pen.get("big"):
		faces += [pen.big] + Array(pen.big.fallbacks)
	for f: Font in faces:
		var file := f as FontFile
		if not file:
			continue
		for c in file.get_cache_count():
			for size: Vector2i in file.get_size_cache_list(c):
				sizes += 1
				var n := file.get_texture_count(c, size)
				var dims := []
				for i in n:
					var img := file.get_texture_image(c, size, i)
					pages += 1
					bytes += img.get_data_size()
					dims.append("%dx%d" % [img.get_width(), img.get_height()])
				list.append("%s%d:%dg:%s" % ["" if f == pen.font else "m" if f == pen.get("big") else "f", size.x, file.get_glyph_list(c, size).size(), ",".join(dims)])
	return "%.1f MB in %d pages over %d sizes [%s]" % [bytes / 1e6, pages, sizes, " ".join(list)]


func _art_paths(dir: String) -> Array:
	var out := []
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".webp") or name.ends_with(".png"):
			out.append(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		out += _art_paths(dir.path_join(sub))
	return out


## Time this frame spent in the game's own steps, to name what a long frame did.
var _parts := {}


func _part(key: String, t: int) -> void:
	_parts[key] = _parts.get(key, 0) + Time.get_ticks_usec() - t


func update(dt: float) -> void:
	var t := Time.get_ticks_usec()
	super(dt)
	_part("update", t)


func paint() -> void:
	var t := Time.get_ticks_usec()
	super()
	_part("paint", t)


func step_sound(dt: float) -> void:
	var t := Time.get_ticks_usec()
	super(dt)
	_part("sound", t)


func flush_tone() -> void:
	var t := Time.get_ticks_usec()
	super()
	_part("tone", t)


func warm_step() -> void:
	var t := Time.get_ticks_usec()
	super()
	_part("warm", t)


func _parts_text() -> String:
	var out := []
	for key: String in _parts:
		out.append("%s %.1f" % [key, _parts[key] / 1000.0])
	return "[" + ", ".join(out) + "]"
