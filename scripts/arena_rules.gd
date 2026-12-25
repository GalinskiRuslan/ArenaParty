# Правила арены: что здесь разрешено. У каждой мини-игры свой набор.
# Правила арены важнее способностей героев.
extends Resource
class_name ArenaRules

# true — очковый режим (упал или 0 HP — возродился), false — выживание (выбыл).
@export var respawn := false
# true — настоящий бой: серии ударов, блок и перекат.
@export var combat := false
# Какие предметы можно притягивать способностью Фокса.
@export var pullable_groups: Array[String] = ["items"]
# Какие ящики падают на арену и как часто: имя -> вес. Чем больше вес по сравнению
# с остальными, тем чаще выпадает. Пустой список — ящиков нет.
@export var item_weights: Dictionary[String, float] = {}


# Какие бонусы бывают в синих ящиках этой арены (тоже с весами). Пусто — синих ящиков нет.
@export var bonus_weights: Dictionary[String, float] = {"speed": 30.0, "shield": 25.0, "impulse": 25.0, "medkit": 20.0}
# Насколько скользкий пол всей арены: 0 — обычный, 0.45 — лёд.
@export var base_grip_loss := 0.0
# Урон кулаком на этой арене (1 — как везде). На Орбите кулак слабее:
# главное оружие там ящики и железки с пола.
@export var fist_damage_scale := 1.0
# Дальше скольких метров нельзя улететь своим прыжком. 0 — без ограничения.
@export var jump_length := 0.0


# Случайный ящик с учётом весов: складываем все веса и "бросаем кубик" на эту сумму.
func pick_item(rng: RandomNumberGenerator) -> String:
	return _pick(item_weights, rng)


func pick_bonus(rng: RandomNumberGenerator) -> String:
	return _pick(bonus_weights, rng)


# rng — генератор случайных чисел матча. У него есть seed ("зерно"): с тем же
# зерном выпадут те же самые числа, и матч можно повторить для проверки.
func _pick(weights: Dictionary[String, float], rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for weight: float in weights.values():
		total += weight
	var roll := rng.randf() * total
	for id: String in weights:
		roll -= weights[id]
		if roll <= 0.0:
			return id
	return weights.keys().back()
