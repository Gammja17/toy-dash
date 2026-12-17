extends "res://src/effects.gd"
## Leaderboard data. Kept on this device until a server is added.

const BOARD_KEEP := 200
const NAME_MAX := 8
const NOBODY := "탐험가"

## id, name, line. The day picks one.
const DAILY_RULES := [
	["dash", "돌진 +1", "돌진을 한 번 더 쓸 수 있어요"],
	["augs", "증강 2개", "증강 둘을 들고 시작해요"],
	["glass", "하트 3칸", "하트는 적지만 점수 +50%"],
	["rich", "골드 2배", "모으는 골드가 두 배예요"],
	["crowd", "적이 우르르", "적이 1.5배, 점수 +30%"]]
const DAILY_STARTS := [1, 3, 5, 7, 9, 11]
const DAILY_WAVES := 5
const DAILY_PRIZE := 100

## Days since 1970 in local time. Tests replace it.
var day_now: Callable = func() -> int:
	return floori((Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60) / 86400.0)
var board_data: Dictionary = {}
var board_run: Dictionary = {}
var board_note := ""


static func clean_name(v: Variant) -> String:
	var out := ""
	for ch in str(v if v != null else ""):
		out += " " if ch.unicode_at(0) <= 32 or ch.unicode_at(0) == 127 or ch == " " or ch == "　" else "" if ch.unicode_at(0) in [0x200b, 0x200c, 0x200d, 0xfeff] else ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges().left(NAME_MAX).strip_edges()


## The same challenge for everyone on the same day: a start wave, so an arena, and one rule.
static func daily_of(day: int) -> Dictionary:
	var h := (day * 2654435761 + 1013904223) & 0xFFFFFFFF
	var mix := func() -> int:
		h = ((h ^ (h >> 15)) * 2246822519 + 3266489917) & 0xFFFFFFFF
		return h >> 8
	var start: int = DAILY_STARTS[mix.call() % DAILY_STARTS.size()]
	var rule: Array = DAILY_RULES[mix.call() % DAILY_RULES.size()]
	var pool := range(LIMIT.size()).filter(func(k: int) -> bool: return LIMIT[k] > 0)
	var a: int = pool.pop_at(mix.call() % pool.size())
	var b: int = pool[mix.call() % pool.size()]
	return {"day": day, "start": start, "goal": start + DAILY_WAVES, "rule": rule[0], "title": rule[1], "line": rule[2], "augs": [a, b]}


## Today's record, cleared when the date has changed.
func daily_today() -> Dictionary:
	var day: int = day_now.call()
	if daily_day != day:
		daily_day = day
		daily_best = 0
		daily_paid = false
	return daily_of(day)


static func board_before(a: Dictionary, b: Dictionary) -> bool:
	if a.score != b.score:
		return a.score > b.score
	if a.wave != b.wave:
		return a.wave > b.wave
	return a.at < b.at


func board_open() -> Dictionary:
	if board_data.size():
		return board_data
	board_data = {"name": "", "runs": []}
	var v: Variant = read_json(board_path)
	if not v is Dictionary:
		return board_data
	board_data.name = clean_name(v.get("name"))
	if v.get("runs") is Array:
		for r in v.runs:
			if not r is Dictionary or whole(r.get("score")) <= 0 or whole(r.get("hero")) >= CAST.size():
				continue
			var title := clean_name(r.get("name"))
			board_data.runs.append({"name": title if title else NOBODY, "score": whole(r.score), "wave": whole(r.get("wave")), "hero": whole(r.get("hero")), "at": str(r.get("at", "")), "daily": whole(r.get("daily"))})
	return board_data


func board_save() -> void:
	var d := board_open()
	d.runs.sort_custom(board_before)
	if d.runs.size() > BOARD_KEEP:
		d.runs.resize(BOARD_KEEP)
	write_json(board_path, d)


## One line per name: the best run of each. Friends can share a phone by changing the name.
## Daily runs only count on their own day's list.
func board_list(day := 0) -> Array:
	var seen := {}
	var runs: Array = board_open().runs.filter(func(r: Dictionary) -> bool: return r.daily == day)
	runs.sort_custom(board_before)
	return runs.filter(func(r: Dictionary) -> bool:
		if seen.has(r.name):
			return false
		seen[r.name] = true
		return true)


func board_me() -> String:
	var title: String = board_open().name
	return title if title else NOBODY


## Called once when a run is over.
func board_submit() -> void:
	if board_run.size() or score <= 0:
		return
	var day: int = run_kit.get("daily", {}).get("day", 0)
	board_run = {"name": board_me(), "score": score, "wave": room, "hero": hero, "at": Time.get_datetime_string_from_system(true) + "Z", "daily": day}
	if day and day == daily_day:
		daily_best = maxi(daily_best, score)
		save()
	board_open().runs.append(board_run)
	board_save()


## Where this run stands, and the next name above it.
func board_place() -> Dictionary:
	if board_run.is_empty():
		return {}
	var ahead := board_list(board_run.daily).filter(func(r: Dictionary) -> bool: return r.name != board_me() and board_before(r, board_run))
	var own: Array = board_open().runs.filter(func(r: Dictionary) -> bool: return not is_same(r, board_run) and r.name == board_run.name and r.daily == board_run.daily)
	return {"rank": ahead.size() + 1, "next": ahead[-1] if ahead.size() else {}, "record": own.size() > 0 and own.all(func(r: Dictionary) -> bool: return r.score < board_run.score)}


func board_rename(v: String) -> void:
	var title := clean_name(v)
	if title.is_empty():
		return
	var d := board_open()
	# The first name claims the nameless runs. Later changes only touch the run just played.
	for r in d.runs:
		if is_same(r, board_run) or d.name.is_empty() and r.name == NOBODY:
			r.name = title
	d.name = title
	board_save()
	board_note = "방금 기록에 이름을 적었어요" if board_run.size() else "이제 이 이름으로 기록해요"
