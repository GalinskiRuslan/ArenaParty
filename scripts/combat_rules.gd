# Общие правила боя: одинаковы для всех героев. Числа — из дизайн-документа v0.1.
# Объект этого класса создавать не нужно, пишем просто CombatRules.HIT_DAMAGE.
class_name CombatRules

const BALANCE_VERSION := "0.2-arenas"

# --- Базовый удар ---
const HIT_DAMAGE := 10.0
const HIT_RANGE := 1.4          # метров
const HIT_SECTOR := 90.0        # градусов
const HIT_COOLDOWN := 0.8
const HIT_WINDUP := 0.2         # подготовка: замах виден до удара
const BASE_IMPULSE := 5.0       # м/с для цели с массой 1

const PUSH_STRIKE := {"anim": "push", "kind": "", "windup": HIT_WINDUP, "cooldown": HIT_COOLDOWN,
	"range": HIT_RANGE, "sector": HIT_SECTOR, "damage": HIT_DAMAGE, "force": 1.0, "lunge": 4.0}

# --- Бои (в документах нет — наша гипотеза) ---
# Серия из трёх ударов. light — короткое оглушение, finish — сбивает с ног.
const COMBO := [
	{"anim": "combo1", "kind": "light", "windup": 0.14, "cooldown": 0.16, "range": 1.5, "sector": 100.0, "damage": 5.0, "force": 0.3, "lunge": 4.0},
	{"anim": "combo2", "kind": "light", "windup": 0.15, "cooldown": 0.18, "range": 1.5, "sector": 100.0, "damage": 6.0, "force": 0.35, "lunge": 4.5},
	{"anim": "combo3", "kind": "finish", "windup": 0.3, "cooldown": 0.6, "range": 1.7, "sector": 110.0, "damage": 11.0, "force": 1.35, "lunge": 6.0},
]
const COMBO_WINDOW := 0.35      # сколько ждать следующего нажатия
const PUSH_BUFFER := 0.22       # нажатие чуть раньше срока не пропадает
const LIGHT_STUN := 0.32
const MAX_JUGGLE := 6           # после стольких ударов подряд герой падает
const DOWN_TIME := 0.95         # лежит и встаёт
const GETUP_TIME := 0.42
const GETUP_PROTECTION := 0.7   # пока встаёт — не ударить
const GUARD_MAX := 40.0
const GUARD_REGEN := 10.0
const GUARD_CHIP := 0.15        # столько урона проходит сквозь блок
const GUARD_BREAK_STUN := 0.9
const DODGE_TIME := 0.38
const DODGE_SPEED := 8.5
const DODGE_COOLDOWN := 1.0

# --- Ограничения ---
const STUN_TIME := 0.35
const STUN_IMMUNITY := 0.5      # после оглушения нельзя оглушить снова
const MAX_SLOW := 0.5           # замедление не больше 50%
const MAX_HAZARD_STUN := 0.5    # ловушка оглушает не дольше
const MAX_GRIP_LOSS := 0.5      # сцепление теряется не больше чем на 50%
const MAX_MASS_WEAR := 1.15     # масса ускоряет износ пола максимум на 15%

# --- Возрождение в очковых режимах ---
const RESPAWN_DELAY := 2.0
const SPAWN_PROTECTION := 1.0

# --- Предметы ---
const PICKUP_TIME := 0.4
const CARRY_SPEED := 0.85       # скорость носителя

# --- Движение (в документе не указано — наша гипотеза) ---
# Отбрасывание затухает в e раз за 1/KNOCKBACK_DECAY секунды. При таком затухании
# дальность ПРЯМО пропорциональна импульсу: дальность = импульс / KNOCKBACK_DECAY,
# то есть 5 м/с уносит примерно на 2 метра. (С постоянным трением дальность росла бы
# как квадрат, и тяжёлые герои получали бы двойное преимущество.)
const KNOCKBACK_DECAY := 2.4
const GRAVITY := 25.0


# Формула отбрасывания из документа:
# dv = 5 * сила / масса цели * модификатор способности * сопротивление цели
static func impulse(attacker: CharacterData, target: CharacterData, modifier := 1.0) -> float:
	return BASE_IMPULSE * attacker.attack_force / target.mass_factor * modifier * target.knockback_resistance
