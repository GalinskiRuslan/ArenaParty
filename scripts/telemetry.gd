# Запись событий боя для балансировки. Каждое событие — одна строка JSON
# в файле user://telemetry.jsonl (папка игры на компьютере).
class_name Telemetry

const FILE := "user://telemetry.jsonl"

static var enabled := true
static var match_id := ""
static var arena_id := ""
static var seed_value := 0
static var _next_event := 0
# Если задать эту функцию, события уходят ещё и в неё (для автотестов).
static var listener := Callable()


static func start_match(arena: String, heroes: Array, match_seed := 0) -> void:
	arena_id = arena
	seed_value = match_seed
	match_id = "%d-%04d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
	log_event("match_started", null, {"heroes": heroes})


static func log_event(type: String, player: Player, data := {}) -> void:
	_next_event += 1
	var event := {
		"type": type, "match_id": match_id, "arena_id": arena_id, "event_id": _next_event,
		"balance_version": CombatRules.BALANCE_VERSION, "seed": seed_value,
		"time": Time.get_ticks_msec(),
	}
	if player:
		event["player"] = player.player_index
		event["character_id"] = player.data.id
		event["bot"] = player.is_bot
	event.merge(data)
	if listener.is_valid():
		listener.call(event)
	if not enabled:
		return
	var file := FileAccess.open(FILE, FileAccess.READ_WRITE if FileAccess.file_exists(FILE) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(JSON.stringify(event))
