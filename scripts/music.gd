# Фоновая музыка и громкость. Глобальный скрипт (Autoload):
#     Music.play("menu")
# Живёт между сценами, поэтому музыка не обрывается при смене экрана.
extends Node

const TRACKS := {
	"menu": preload("res://music/menu.ogg"),
	"sumo": preload("res://music/sumo.ogg"),
	"coins": preload("res://music/coins.ogg"),
	"tiles": preload("res://music/tiles.ogg"),
	"overload": preload("res://music/overload.ogg"),
	"ice": preload("res://music/ice.ogg"),
	"factory": preload("res://music/factory.ogg"),
}
const FADE := 1.0                 # за сколько секунд один трек сменяет другой
const SILENCE_DB := -60.0         # практически тишина
const SETTINGS_FILE := "user://settings.cfg"

# Громкость от 0.0 до 1.0. Меняется в меню и сохраняется на диск.
var music_volume := 0.6
var sfx_volume := 1.0

var _current := ""
# Два проигрывателя: один затихает, другой в это время набирает громкость.
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _fade_tween: Tween
var _pitch_tween: Tween
var _duck_tween: Tween


func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_db = SILENCE_DB
		add_child(player)
		_players.append(player)
	for track: AudioStreamOggVorbis in TRACKS.values():
		track.loop = true  # доиграл — начать сначала
	_load_settings()


# Включить трек. Если он уже играет — ничего не делать.
func play(track: String) -> void:
	hurry(false)
	if track == _current:
		return
	_current = track

	var old := _players[_active]
	_active = 1 - _active  # 0 -> 1 -> 0 ...
	var new := _players[_active]
	new.stream = TRACKS[track]
	new.volume_db = SILENCE_DB
	new.play()

	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel()
	_fade_tween.tween_property(new, "volume_db", 0.0, FADE) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_property(old, "volume_db", SILENCE_DB, FADE) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_fade_tween.chain().tween_callback(old.stop)


# "Поторопись!": музыка играет чуть быстрее и выше.
func hurry(on: bool) -> void:
	if _pitch_tween:
		_pitch_tween.kill()
	_pitch_tween = create_tween().set_parallel()
	for player in _players:
		_pitch_tween.tween_property(player, "pitch_scale", 1.12 if on else 1.0, 0.6)


# Приглушить музыку на несколько секунд, чтобы было слышно победную мелодию.
# Этот приём в звукорежиссуре называется "дакинг".
func duck(seconds: float) -> void:
	var effect := AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectAmplify
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(effect, "volume_db", -14.0, 0.15)
	_duck_tween.tween_interval(seconds)
	_duck_tween.tween_property(effect, "volume_db", 0.0, 0.8)


# ---------------------------------------------------------------------------
#  Громкость. Звук идёт по "шинам" (каналам микшера):
#     музыка -> шина Music \
#                           > шина Master -> колонки
#     звуки  -> шина Sfx   /
#  Шины описаны в файле default_bus_layout.tres
#  (в редакторе — вкладка "Аудио" внизу).
# ---------------------------------------------------------------------------
func set_music_volume(value: float) -> void:
	music_volume = value
	_apply_volume("Music", value)
	_save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = value
	_apply_volume("Sfx", value)
	_save_settings()


func _apply_volume(bus: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	# Ухо слышит громкость "не линейно", поэтому её меряют в децибелах.
	# linear_to_db переводит понятные 0..1 в децибелы.
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(index, value <= 0.0)


# ConfigFile — простой файл настроек. "user://" — личная папка игры на
# компьютере игрока: туда можно писать, а в "res://" в готовой игре нельзя.
func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.save(SETTINGS_FILE)


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_FILE) == OK:
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "sfx", sfx_volume)
	_apply_volume("Music", music_volume)
	_apply_volume("Sfx", sfx_volume)
