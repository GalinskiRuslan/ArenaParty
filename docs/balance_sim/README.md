# Стенд баланса: боты играют сами

Папка `docs/` закрыта для Godot файлом `.gdignore`, поэтому эти скрипты редактор не видит и не ругается.

## Как это работает
1. Копия проекта кладётся в отдельную папку (например `sim/v02b`), чтобы не мешать открытому редактору.
2. В копию кладутся `_sim.gd`, `_sim.tscn`, `sim_runner.gd` (переименовать в `_sim_runner.gd`).
3. В копии `scripts/game.gd` нужно добавить `var forced_hero := ""` и в `_pick_bot_heroes()` (после `free.shuffle()` не забыть `free.erase(forced_hero)` и после цикла `hero_choice[randi() % 4] = forced_hero`). Это нужно только для проверок «герой в каждом раунде».
4. Запуск одного процесса:
   `Godot_console.exe --headless --path <копия> --fixed-fps 60 res://_sim.tscn -- arena=fight rounds=50 out=<файл>.jsonl`
   Арены: fight, coins, tiles, orbit, overload, ice, factory. Дополнительно: `force=grom`, `tweak=grom:move_speed:5.6`.
5. `run_variant.sh` запускает 18 процессов сразу, `analyze.py` собирает таблицу, `exp.sh` и `expstat.py` — проверки по одному герою.

В скриптах `.sh` и `.py` пути к рабочей папке прописаны под тот сеанс — поправьте переменную `S`.

`--fixed-fps 60` важен: игра идёт быстрее реального времени, но каждый кадр — ровно 1/60 секунды, как в настоящей игре.
