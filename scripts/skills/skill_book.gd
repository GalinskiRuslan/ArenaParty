# Книга умений арен: на каждой арене у каждого героя своё второе умение (кнопка Q).
# Здесь только данные. Как работает каждый вид (kind), написано в arena_skill.gd.
#
#   name, text — что показать игроку;  cd — перезарядка, секунд
#   kind — вид умения;  windup — подготовка, которую видят соперники
#   dmg — урон, force — отбрасывание (1 — как обычный удар), stun — оглушение
#   slow — [сила, секунд];  остальное зависит от вида
class_name SkillBook

const ARENAS: Array[String] = ["fight", "coins", "tiles", "orbit", "overload", "ice", "factory"]
const ARENA_NAMES := {"fight": "Бои", "coins": "Монеты", "tiles": "Шаткий пол", "orbit": "Орбита", "overload": "Перегрузка", "ice": "Льдина", "factory": "Завод"}

const BOOK := {
	"fight": {
		"glitch": {"name": "Сбой", "text": "снаряд: урон 8 и замедление 35% на 2 с.", "cd": 8.0, "kind": "shot", "dmg": 8.0, "force": 0.4, "slow": [0.35, 2.0], "range": 9.0, "speed": 13.0, "windup": 0.2},
		"bolt": {"name": "Молот с неба", "text": "прыжок на 3,5 м, удар вокруг: урон 14.", "cd": 11.0, "kind": "leap", "dmg": 14.0, "force": 1.3, "distance": 3.5, "radius": 2.2},
		"volt": {"name": "Вихрь", "text": "рывок 4,5 м сквозь врагов: урон 10 каждому.", "cd": 9.0, "kind": "dash", "dmg": 10.0, "force": 0.7, "distance": 4.5, "pierce": true},
		"flask": {"name": "Кислота", "text": "лужа 2 м на 4 с: 6 урона в секунду врагам.", "cd": 12.0, "kind": "zone", "radius": 2.0, "time": 4.0, "tick": 6.0, "distance": 2.6, "windup": 0.35},
		"bit": {"name": "Турель", "text": "4 с стреляет по ближайшему врагу, урон 2.", "cd": 15.0, "kind": "turret", "dmg": 2.0, "time": 4.0, "rate": 0.8, "range": 7.0},
		"mira": {"name": "Подмена", "text": "появляется за спиной врага (до 6 м), удар 10.", "cd": 11.0, "kind": "blink_behind", "dmg": 10.0, "force": 0.5, "range": 6.0, "windup": 0.2},
		"fox": {"name": "Крюк", "text": "притягивает врага впереди (до 6,5 м), урон 6.", "cd": 9.0, "kind": "hook", "dmg": 6.0, "range": 6.5, "windup": 0.25},
		"grom": {"name": "Каменная стена", "text": "стена перед собой на 4 с, 40 прочности.", "cd": 12.0, "kind": "wall", "hp": 40.0, "time": 4.0, "width": 3.2, "wall": "stone"},
	},
	"coins": {
		"glitch": {"name": "Взлом кошелька", "text": "снаряд крадёт 3 монеты.", "cd": 10.0, "kind": "shot", "dmg": 0.0, "op": "steal", "amount": 3, "range": 8.0, "speed": 12.0, "windup": 0.2},
		"bolt": {"name": "Магнитная перчатка", "text": "притягивает обычные монеты в 4 м.", "cd": 11.0, "kind": "op", "op": "magnet", "radius": 4.0, "windup": 0.3},
		"volt": {"name": "Спринт", "text": "скорость +40% на 3 с.", "cd": 10.0, "kind": "buff", "buff": "speed", "power": 0.4, "time": 3.0},
		"flask": {"name": "Липучка", "text": "лужа 2,2 м на 5 с: враги в ней на 40% медленнее.", "cd": 11.0, "kind": "zone", "radius": 2.2, "time": 5.0, "slow": [0.4, 0.4], "distance": 2.6, "windup": 0.3},
		"bit": {"name": "Дрон-сборщик", "text": "3 с собирает для вас обычные монеты.", "cd": 15.0, "kind": "drone", "time": 3.0, "speed": 3.5},
		"mira": {"name": "Фальшивая монета", "text": "ловушка-обманка: 2 монеты врага рассыпятся.", "cd": 7.0, "kind": "mine", "look": "coin", "dmg": 4.0, "force": 0.4, "time": 12.0, "slow": [0.3, 1.0]},
		"fox": {"name": "Воришка", "text": "рывок 3,5 м: задетый теряет 2 монеты в вашу пользу.", "cd": 11.0, "kind": "dash", "dmg": 0.0, "op": "steal", "amount": 2, "distance": 3.5, "pierce": true},
		"grom": {"name": "Землетрясение", "text": "удар вокруг 3,5 м: враги рассыпают монеты.", "cd": 12.0, "kind": "blast", "dmg": 4.0, "force": 0.5, "radius": 3.5, "windup": 0.5},
	},
	"tiles": {
		"glitch": {"name": "Перезапуск", "text": "чинит целые плитки в 2,5 м.", "cd": 10.0, "kind": "op", "op": "repair", "radius": 2.5, "windup": 0.3},
		"bolt": {"name": "Клёпка", "text": "плитки в 1,8 м держатся вдвое дольше 6 с.", "cd": 12.0, "kind": "op", "op": "armor", "radius": 1.8, "time": 6.0, "windup": 0.3},
		"volt": {"name": "Лёгкий шаг", "text": "2,5 с не изнашивает плитки, скорость +15%.", "cd": 14.0, "kind": "buff", "buff": "light", "power": 1.0, "time": 2.5, "speed": 0.15},
		"flask": {"name": "Разъедание", "text": "колба портит плитки в 3 м впереди на 60%.", "cd": 9.0, "kind": "op", "op": "corrode", "radius": 1.6, "amount": 0.6, "distance": 3.0, "windup": 0.4, "anim": "throw"},
		"bit": {"name": "Мостик", "text": "возвращает до 3 упавших плиток впереди.", "cd": 13.0, "kind": "op", "op": "bridge", "count": 3, "radius": 4.5, "windup": 0.3},
		"mira": {"name": "Рокировка", "text": "меняется местами с врагом (до 5 м).", "cd": 12.0, "kind": "swap", "range": 5.0, "windup": 0.4},
		"fox": {"name": "Подкоп", "text": "плитка под ближайшим врагом (до 4 м) задрожит.", "cd": 11.0, "kind": "op", "op": "dig", "range": 4.0, "windup": 0.45},
		"grom": {"name": "Топот", "text": "плитки вокруг (2,6 м) портятся на 45%, врагов толкает.", "cd": 11.0, "kind": "blast", "dmg": 0.0, "force": 0.5, "radius": 2.6, "op": "stomp", "amount": 0.45, "windup": 0.5},
	},
	"orbit": {
		"glitch": {"name": "Взлом таймера", "text": "горящий динамит в 7 м взрывается сразу.", "cd": 10.0, "kind": "op", "op": "detonate", "radius": 7.0, "windup": 0.25},
		"bolt": {"name": "Сварка", "text": "чинит трещины и 1 дыру в 2,5 м.", "cd": 14.0, "kind": "op", "op": "weld", "radius": 2.5, "count": 1, "windup": 0.35},
		"volt": {"name": "Прыжок через пропасть", "text": "прыжок на 4 м, при приземлении урон 6.", "cd": 9.0, "kind": "leap", "dmg": 6.0, "force": 0.8, "distance": 4.0, "radius": 1.6},
		"flask": {"name": "Липкий гель", "text": "лужа 2,2 м на 5 с: враги в ней на 40% медленнее.", "cd": 11.0, "kind": "zone", "radius": 2.2, "time": 5.0, "slow": [0.4, 0.4], "distance": 2.6, "windup": 0.3},
		"bit": {"name": "Заплатка", "text": "возвращает до 3 выбитых плит впереди.", "cd": 13.0, "kind": "op", "op": "bridge", "count": 3, "radius": 4.5, "windup": 0.3},
		"mira": {"name": "Рокировка", "text": "меняется местами с врагом (до 5 м).", "cd": 12.0, "kind": "swap", "range": 5.0, "windup": 0.4},
		"fox": {"name": "Динамит из рукава", "text": "в свободных руках появляется динамит.", "cd": 13.0, "kind": "op", "op": "conjure", "item": "dynamite", "windup": 0.2},
		"grom": {"name": "Ударная плита", "text": "удар вокруг 2,6 м: урон 6, враги отлетают.", "cd": 12.0, "kind": "blast", "dmg": 6.0, "force": 1.1, "radius": 2.6, "windup": 0.5},
	},
	"overload": {
		"glitch": {"name": "Перехват", "text": "включает ближайший излучатель.", "cd": 12.0, "kind": "op", "op": "fire_emitter", "windup": 0.3},
		"bolt": {"name": "Заземление", "text": "удар вокруг 2,6 м: урон 5, толкает.", "cd": 11.0, "kind": "blast", "dmg": 5.0, "force": 1.1, "radius": 2.6, "windup": 0.45},
		"volt": {"name": "Заряд", "text": "3 с скорость +25%, касание бьёт током на 6.", "cd": 12.0, "kind": "buff", "buff": "shock", "power": 6.0, "time": 3.0, "speed": 0.25},
		"flask": {"name": "Лечебный туман", "text": "облако 1,8 м на 4 с лечит вас по 4 HP в секунду.", "cd": 15.0, "kind": "zone", "radius": 1.8, "time": 4.0, "heal": 4.0, "distance": 0.0, "windup": 0.3},
		"bit": {"name": "Разрядник", "text": "5 с бьёт ближайшего врага током, урон 2.", "cd": 14.0, "kind": "turret", "dmg": 2.0, "time": 5.0, "rate": 0.9, "range": 6.0},
		"mira": {"name": "Шаг сквозь тень", "text": "мгновенно переносится на 4 м вперёд.", "cd": 8.0, "kind": "blink", "distance": 4.0},
		"fox": {"name": "Лассо", "text": "притягивает врага впереди (до 6 м), урон 4.", "cd": 9.0, "kind": "hook", "dmg": 4.0, "range": 6.0, "windup": 0.25},
		"grom": {"name": "Плита", "text": "стена перед собой на 5 с, 40 прочности.", "cd": 12.0, "kind": "wall", "hp": 40.0, "time": 5.0, "width": 3.0, "wall": "stone"},
	},
	"ice": {
		"glitch": {"name": "Перегрев", "text": "снаряд нагружает лёд в точке попадания.", "cd": 9.0, "kind": "shot", "dmg": 4.0, "force": 0.3, "op": "crack", "amount": 2.5, "radius": 0.5, "range": 8.0, "speed": 12.0, "windup": 0.25},
		"bolt": {"name": "Ледокол", "text": "удар вокруг 2,5 м: толкает и трескает лёд.", "cd": 11.0, "kind": "blast", "dmg": 5.0, "force": 1.0, "radius": 2.5, "op": "crack_around", "amount": 1.5, "windup": 0.5},
		"volt": {"name": "Коньки", "text": "4 с не скользит, скорость +15%.", "cd": 11.0, "kind": "buff", "buff": "skates", "power": 1.0, "time": 4.0, "speed": 0.15},
		"flask": {"name": "Жидкий азот", "text": "залечивает трещины в 2,5 м.", "cd": 11.0, "kind": "op", "op": "refreeze", "radius": 2.5, "windup": 0.3},
		"bit": {"name": "Шипы", "text": "3 с отбрасывание слабее на 60%.", "cd": 12.0, "kind": "buff", "buff": "steady", "power": 0.6, "time": 3.0},
		"mira": {"name": "Снежная пелена", "text": "2,5 с невидима, удар её раскрывает.", "cd": 12.0, "kind": "vanish", "time": 2.5},
		"fox": {"name": "Тройной снежок", "text": "три снежка веером: урон 4, толкают.", "cd": 9.0, "kind": "fan", "count": 3, "dmg": 4.0, "force": 0.7, "range": 7.0, "speed": 11.0, "windup": 0.25},
		"grom": {"name": "Ледяная глыба", "text": "глыба перед собой на 6 с, 30 прочности.", "cd": 12.0, "kind": "wall", "hp": 30.0, "time": 6.0, "width": 2.0, "wall": "ice"},
	},
	"factory": {
		"glitch": {"name": "Реверс", "text": "разворачивает все конвейеры (с сигналом).", "cd": 14.0, "kind": "op", "op": "reverse", "windup": 0.3},
		"bolt": {"name": "Пневмоудар", "text": "удар вокруг 2,8 м: враги роняют капсулы.", "cd": 11.0, "kind": "blast", "dmg": 5.0, "force": 0.8, "radius": 2.8, "windup": 0.45},
		"volt": {"name": "Курьер", "text": "3 с капсула не замедляет, скорость +15%.", "cd": 11.0, "kind": "buff", "buff": "porter", "power": 1.0, "time": 3.0, "speed": 0.15},
		"flask": {"name": "Смазка", "text": "скользкая лужа 2,2 м на 5 с.", "cd": 10.0, "kind": "zone", "radius": 2.2, "time": 5.0, "grip": 0.45, "distance": 2.6, "windup": 0.3},
		"bit": {"name": "Дрон-носильщик", "text": "приносит ближайшую обычную капсулу (до 6 м).", "cd": 14.0, "kind": "op", "op": "fetch", "radius": 6.0, "windup": 0.3},
		"mira": {"name": "Исчезновение", "text": "2,5 с невидима, удар её раскрывает.", "cd": 12.0, "kind": "vanish", "time": 2.5},
		"fox": {"name": "Лисий прыжок", "text": "рывок 4 м: задетый роняет то, что несёт.", "cd": 12.0, "kind": "dash", "dmg": 4.0, "force": 0.4, "distance": 4.0, "pierce": true},
		"grom": {"name": "Завал", "text": "стена перед собой на 5 с, 40 прочности.", "cd": 12.0, "kind": "wall", "hp": 40.0, "time": 5.0, "width": 3.2, "wall": "stone"},
	},
}


static func find(arena: String, hero: String) -> Dictionary:
	return BOOK.get(arena, {}).get(hero, {})
