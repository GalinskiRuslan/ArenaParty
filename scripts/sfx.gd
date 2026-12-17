# Звуки. Глобальный скрипт (Autoload), как и Game: из любого места пишем
#     Sfx.play("hit")
# Он живёт между сценами, поэтому щелчок кнопки "Играть" не обрывается,
# когда меню удаляется и загружается арена.
extends Node

# Название -> файл. Чтобы заменить звук, положите другой .wav с тем же именем.
const SOUNDS := {
	"push": preload("res://sounds/push.wav"),            # взмах при толчке
	"hit": preload("res://sounds/hit.wav"),              # попадание
	"land": preload("res://sounds/land.wav"),            # приземление
	"step": preload("res://sounds/step.wav"),            # шаг
	"splash": preload("res://sounds/splash.wav"),        # падение в воду
	"beep": preload("res://sounds/beep.wav"),            # 3, 2, 1
	"go": preload("res://sounds/go.wav"),                # "Толкай!"
	"shrink": preload("res://sounds/shrink.wav"),        # арена сжимается
	"round_win": preload("res://sounds/round_win.wav"),
	"match_win": preload("res://sounds/match_win.wav"),
	"coin": preload("res://sounds/coin.wav"),            # подобрали монету
	"ruby": preload("res://sounds/ruby.wav"),            # подобрали рубин
	"coin_drop": preload("res://sounds/coin_drop.wav"),  # рассыпали монеты
	"crack": preload("res://sounds/crack.wav"),          # плитка треснула
	"tile_fall": preload("res://sounds/tile_fall.wav"),  # плитка упала
	# --- способности и предметы ---
	"glitch": preload("res://sounds/glitch.wav"),
	"charge": preload("res://sounds/charge.wav"),
	"shockwave": preload("res://sounds/shockwave.wav"),
	"dash": preload("res://sounds/dash.wav"),
	"bubble": preload("res://sounds/bubble.wav"),
	"splat": preload("res://sounds/splat.wav"),
	"shield": preload("res://sounds/shield.wav"),
	"shield_break": preload("res://sounds/shield_break.wav"),
	"decoy": preload("res://sounds/decoy.wav"),
	"pop": preload("res://sounds/pop.wav"),
	"pull": preload("res://sounds/pull.wav"),
	"anchor": preload("res://sounds/anchor.wav"),
	"pickup": preload("res://sounds/pickup.wav"),
	"crate_break": preload("res://sounds/crate_break.wav"),
	"knock_out": preload("res://sounds/knock_out.wav"),
	# --- ящики ---
	"explosion": preload("res://sounds/explosion.wav"),
	"freeze": preload("res://sounds/freeze.wav"),
	"fuse": preload("res://sounds/fuse.wav"),
	"metal": preload("res://sounds/metal.wav"),
	"bonus": preload("res://sounds/bonus.wav"),
	# --- арены ---
	"warn": preload("res://sounds/warn.wav"),
	"zap": preload("res://sounds/zap.wav"),
	"laser": preload("res://sounds/laser.wav"),
	"wave": preload("res://sounds/wave.wav"),
	"press": preload("res://sounds/press.wav"),
	"deliver": preload("res://sounds/deliver.wav"),
	"gold": preload("res://sounds/gold.wav"),
	"ice_crack": preload("res://sounds/ice_crack.wav"),
	"ice_break": preload("res://sounds/ice_break.wav"),
	"horn": preload("res://sounds/horn.wav"),
	"denied": preload("res://sounds/denied.wav"),
	"power_down": preload("res://sounds/power_down.wav"),
	"click": preload("res://sounds/click.wav"),          # нажали кнопку меню
	"tick": preload("res://sounds/tick.wav"),            # перешли на другую кнопку
}

# Один AudioStreamPlayer играет один звук за раз. Если толкнутся сразу двое,
# нужны два проигрывателя — поэтому заводим целый набор и используем по очереди.
const VOICES := 16

var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = "Sfx"  # отдельный канал: громкость звуков не зависит от музыки
		add_child(voice)
		_voices.append(voice)


# volume_db — громкость в децибелах: 0 как есть, -6 примерно вдвое тише.
# pitch_random — насколько случайно менять высоту: одинаковые удары подряд
# звучат как пулемёт, а чуть разные — естественно.
func play(sound: String, volume_db := 0.0, pitch_random := 0.0) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = SOUNDS[sound]
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(1.0 - pitch_random, 1.0 + pitch_random)
	voice.play()


# M — выключить/включить звук. "Шина" (bus) — канал микшера;
# шина 0 называется Master, через неё проходит вообще весь звук игры.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
