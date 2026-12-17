#!/bin/bash
# Использование: run_variant.sh <папка_проекта> <имя_результата> [множитель]
S="C:/Users/Руслан-ПК/AppData/Local/Temp/claude/s/843647179535/scratchpad/sim"
G="C:/Users/Руслан-ПК/Desktop/оздание игр/Godot/Godot_v4.7.2-stable_win64_console.exe"
P="$S/$1"; OUT="$S/results/$2"; K=${3:-1}
mkdir -p "$OUT" "$S/logs/$2"
jobs=()
# Длинные арены первыми, чтобы не ждать хвост.
for i in $(seq 1 $((12*K))); do jobs+=("factory 25 f$i"); done
for i in $(seq 1 $((10*K))); do jobs+=("overload 50 o$i" "ice 50 i$i" "orbit 50 b$i" "tiles 50 t$i" "coins 50 c$i"); done
for i in $(seq 1 $((20*K))); do jobs+=("fight 50 g$i"); done
printf '%s\n' "${jobs[@]}" | xargs -P 18 -L 1 bash -c 'cd "'"$P"'" && "'"$G"'" --headless --path . --fixed-fps 60 res://_sim.tscn -- arena=$0 rounds=$1 out="'"$OUT"'/$0_$2.jsonl" > "'"$S"'/logs/'"$2"'/$0_$2.log" 2>&1'
echo DONE
