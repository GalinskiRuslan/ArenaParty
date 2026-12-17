"""Разбор результатов стенда: python analyze.py <папка результатов> [вторая папка для сравнения]"""
import glob, json, math, statistics, sys, collections

HEROES = ["bolt", "bit", "grom", "glitch", "mira", "fox", "flask", "volt"]
RU = {"bolt": "Болт", "bit": "Бит", "grom": "Гром", "glitch": "Глитч", "mira": "Мира", "fox": "Фокс", "flask": "Фласк", "volt": "Вольт"}
ARENAS = ["fight", "coins", "tiles", "orbit", "overload", "ice", "factory"]
ARENA_RU = {"fight": "Бои", "coins": "Монеты", "tiles": "Пол", "orbit": "Орбита", "overload": "Перегр.", "ice": "Льдина", "factory": "Завод"}


def load(folder):
    rows = collections.defaultdict(list)
    for path in glob.glob(folder + "/*.jsonl"):
        for line in open(path, encoding="utf-8"):
            if line.strip():
                row = json.loads(line)
                rows[row["arena"]].append(row)
    return rows


def stats(rows):
    app = collections.Counter()
    win = collections.Counter()
    for r in rows:
        for h in r["heroes"]:
            app[h] += 1
        if r["winner"] in HEROES:
            win[r["winner"]] += 1
    return app, win


def pct(w, n):
    if n == 0:
        return None, None
    p = w / n
    return 100 * p, 196 * math.sqrt(p * (1 - p) / n)


def cell(app, win, h):
    p, ci = pct(win[h], app[h])
    if p is None:
        return "   —   "
    flag = "*" if (p - ci > 30 or p + ci < 20) else " "
    return f"{p:3.0f}%±{ci:2.0f}{flag}"


def report(rows):
    print("Раундов: " + ", ".join(f"{ARENA_RU[a]} {len(rows[a])}" for a in ARENAS if rows[a]))
    print("Герой   " + " ".join(f"{ARENA_RU[a]:>9}" for a in ARENAS if rows[a]))
    per = {a: stats(rows[a]) for a in ARENAS if rows[a]}
    for h in HEROES:
        print(f"{RU[h]:7} " + " ".join(f"{cell(*per[a], h):>9}" for a in per))
    print("* — интервал целиком вне 20–30%")
    print()
    for a in per:
        rs = rows[a]
        seats = collections.Counter(r["winner_seat"] for r in rs)
        n = len(rs)
        draws = seats.get(-1, 0)
        stuck = seats.get(-2, 0)
        med = statistics.median(r["seconds"] for r in rs)
        print(f"{ARENA_RU[a]:8} места {[seats.get(i, 0) for i in range(4)]} ничьих {draws} зависло {stuck} медиана {med:.0f} с")


if __name__ == "__main__":
    for folder in sys.argv[1:]:
        print("#### " + folder)
        report(load(folder))
        print()
