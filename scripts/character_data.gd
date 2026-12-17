# Паспорт героя. Resource — это "файл с данными": на каждого героя свой .tres
# в папке data/heroes. Откройте его двойным кликом, и все числа можно менять
# в Инспекторе, не трогая код.
extends Resource
class_name CharacterData

@export var id := ""
@export var display_name := ""
@export var title := ""                 # "Хакер", "Механик"...
@export var role := ""
@export var theme_color := Color.WHITE

@export_group("Характеристики")
@export var max_hp := 100.0
@export var move_speed := 5.5
@export var acceleration := 45.0
@export var mass_factor := 1.0
@export var attack_force := 1.0

@export_group("Пассивная способность")
@export var passive_text := ""
@export var knockback_resistance := 1.0   # Болт: 0.9
@export var slow_time_factor := 1.0       # Глитч: 0.8
@export var stun_time_factor := 1.0       # Бит: 0.8
@export var grip_loss_factor := 1.0       # Фласк: 0.8
@export var pickup_time_factor := 1.0     # Фокс: 0.8

@export_group("Ящики: подъём и бросок (у каждого героя свои)")
@export var lift_time := 0.4           # сколько секунд поднимает обычный ящик
@export var throw_windup := 0.12       # замах: от нажатия до броска
@export var throw_power := 1.0         # скорость броска: больше — дальше
@export var throw_arc := 1.5           # подброс вверх: больше — навесом, над головами
@export var carry_strength := 1.0      # сила: тяжёлое поднимает быстрее и несёт легче
@export_enum("toss", "heave", "lob", "spin", "shove") var throw_style := "toss"

@export_group("Активная способность")
@export var ability_script: Script
@export var ability_name := ""
@export var ability_text := ""
@export var ability_cooldown := 12.0

@export_group("Внешний вид")
@export var model_scene: PackedScene
@export var color_texture: Texture2D
@export var portrait: Texture2D
@export var model_scale := 1.12
@export var model_offset := 1.097         # на сколько поднять модель, чтобы стояла на полу

@export_group("Рейтинг 1-5 (только для экрана выбора)")
@export var rating_speed := 3
@export var rating_power := 3
@export var rating_defence := 3
@export var rating_control := 3
