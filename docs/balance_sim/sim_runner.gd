# Стенд для боёв ботов. Запускается как главная сцена _sim.tscn.
# Аргументы после "--": arena=fight rounds=100 out=C:/.../fight_1.jsonl
# Одна строка результата на раунд: герои по местам, победитель, длительность.
extends Node

const MAX_FRAMES := 60 * 420   # раунд дольше 7 минут игры считаем зависшим

var _arena := "fight"
var _target := 50
var _out := ""
var _done := 0
var _heroes: Array = []
var _start_frame := 0
var _active := false
var _stats := {}
var _tweaks := ""
var _keep: Array = []   # держим паспорта в памяти, иначе правка пропадёт при перезагрузке


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		match kv[0]:
			"arena": _arena = kv[1]
			"rounds": _target = int(kv[1])
			"out": _out = kv[1]
			"force": Game.set("forced_hero", kv[1])
			"tweak": _tweaks = kv[1]
	# tweak=герой:свойство:число,герой:свойство:число — правка паспорта героя на лету.
	for item in _tweaks.split(",", false):
		var p := item.split(":")
		var data := Game.hero_data(p[0])
		data.set(p[1], float(p[2]))
		_keep.append(data)
	Telemetry.enabled = false
	Telemetry.listener = _on_event
	Game.human_players = 0
	Game.wins_to_win = 1
	for i in Game.MINIGAMES.size():
		if Game.MINIGAMES[i].id == _arena:
			Game.selected_game = i
	_start.call_deferred()


func _start() -> void:
	_active = false
	Game.start_match()


func _on_event(event: Dictionary) -> void:
	if event.type == "match_started":
		_heroes = event.heroes.duplicate()
		_stats = {}
		_start_frame = Engine.get_physics_frames()
		_active = true
	elif _active:
		_count(event)
	if event.type == "match_ended" and _active:
		_active = false
		var row := {"arena": _arena, "heroes": _heroes,
			"winner_seat": event.get("player", -1), "winner": event.get("character_id", ""),
			"seconds": (Engine.get_physics_frames() - _start_frame) / 60.0, "stats": _stats}
		_write(row)


func _write(row: Dictionary) -> void:
	var file := FileAccess.open(_out, FileAccess.READ_WRITE if FileAccess.file_exists(_out) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify(row))
	file.close()
	_done += 1
	if _done >= _target:
		get_tree().quit()
	else:
		_start.call_deferred()


func _physics_process(_delta: float) -> void:
	if _active and Engine.get_physics_frames() - _start_frame > MAX_FRAMES:
		_write({"arena": _arena, "heroes": _heroes, "winner_seat": -2, "winner": "timeout", "seconds": MAX_FRAMES / 60.0})
		_active = false


func _bump(hero: String, key: String, amount := 1.0) -> void:
	if not _stats.has(hero):
		_stats[hero] = {}
	_stats[hero][key] = _stats[hero].get(key, 0.0) + amount


func _count(event: Dictionary) -> void:
	var hero: String = event.get("character_id", "")
	if hero == "":
		return
	var t: String = event.type
	if t == "hit":
		_bump(hero, "dmg_dealt", event.damage)
		_bump(event.target_id, "dmg_taken", event.damage)
	elif t == "player_eliminated":
		_bump(hero, "elim_" + str(event.get("reason", "")))
		_stats[hero]["elim_t"] = (Engine.get_physics_frames() - _start_frame) / 60.0
	elif t == "attack":
		_bump(hero, "attack")
		_bump(hero, "hits", float(event.get("hits", 0)))
	elif t == "ability_used":
		_bump(hero, "ab:" + str(event.get("ability", "")))
	elif t in ["item_picked", "resource_delivered", "bonus_taken"]:
		_bump(hero, t)
