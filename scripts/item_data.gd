# Паспорт предмета: как CharacterData у героев. На каждый вид — файл .tres
# в папке data/items. Числа меняются в Инспекторе, без кода.
extends Resource
class_name ItemData

# Что происходит, когда предмет ломается (или срабатывает).
enum Effect { NONE, EXPLODE, ICE, BONUS }
enum Shape { BOX, SPHERE, CAPSULE }

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var effect := Effect.NONE
@export var color := Color.WHITE       # цвет искр, надписей и обломков
@export var hp := 20.0                 # прочность. 0 — сломать нельзя
@export var mass := 1.0                # тяжёлое летит ближе и хуже сдвигается
@export var carryable := true          # можно ли взять в руки
@export var pullable := true           # может ли притянуть Фокс
@export var points := 0                # сколько очков за доставку (0 — не ресурс)
@export var fixed_carry_speed := 0.0   # больше 0: все несут его с этой скоростью, м/с (ресурсы завода)
@export var fixed_lift_time := 0.0     # больше 0: все герои поднимают за это время (Фокс на 20% быстрее), как ресурсы завода

@export_group("Бросок")
@export var throw_damage := 10.0
@export var force := 1.0               # множитель отбрасывания
@export var carry_speed := 0.85        # скорость того, кто несёт
@export var impact_damage := 10.0      # сколько прочности теряет сам предмет при броске

@export_group("Область (взрыв, лёд)")
@export var radius := 0.0
@export var fuse := 1.2                # предупреждение перед взрывом
@export var power := 0.0               # для льда: потеря сцепления
@export var duration := 0.0
@export var floor_damage := 0         # сколько прочности снимает с плит пола (взрыв, падение)
@export var touch_trigger := false    # взрывается от касания (гремучий ящик)
@export var countdown := false        # показывать цифры таймера над ящиком
@export var impact_explode := false   # брошенный взрывается сразу, как только во что-то попал (динамит)
@export var kick_fuse := 0.0          # от удара скользит и взрывается через столько секунд (0 — как fuse)

@export_group("Внешний вид")
@export var shape := Shape.BOX
@export var texture: Texture2D         # нет текстуры — красим цветом color
@export var size := Vector3(0.8, 0.8, 0.8)
@export var icon: Texture2D
