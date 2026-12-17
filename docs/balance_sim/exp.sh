#!/bin/bash
# exp.sh <метка> <арена> <раундов_всего> <процессов> <герой> <tweak>   (папка v02a, герой участвует в каждом раунде)
S="C:/Users/Руслан-ПК/AppData/Local/Temp/claude/s/843647179535/scratchpad/sim"
G="C:/Users/Руслан-ПК/Desktop/оздание игр/Godot/Godot_v4.7.2-stable_win64_console.exe"
L=$1; A=$2; N=$3; P=$4; H=$5; T=$6
mkdir -p "$S/results/exp" "$S/logs/exp"
per=$(( (N + P - 1) / P ))
for i in $(seq 1 $P); do
  ( cd "$S/v02a" && "$G" --headless --path . --fixed-fps 60 res://_sim.tscn -- arena=$A rounds=$per force=$H tweak="$T" out="$S/results/exp/${L}_$i.jsonl" > "$S/logs/exp/${L}_$i.log" 2>&1 ) &
done
wait
