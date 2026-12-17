import glob, json, sys, statistics, math, collections
S="C:/Users/Руслан-ПК/AppData/Local/Temp/claude/s/843647179535/scratchpad/sim/results/exp/"
H=sys.argv[1]
for label in sys.argv[2:]:
    rows=[json.loads(l) for p in glob.glob(S+label+"_*.jsonl") for l in open(p,encoding="utf-8") if l.strip()]
    n=len(rows); w=sum(1 for r in rows if r["winner"]==H)
    p=w/n; ci=196*math.sqrt(p*(1-p)/n)
    def m(k): return statistics.mean(r["stats"].get(H,{}).get(k,0) for r in rows)
    print(f"{label:10} n={n:4} {H} wins {100*p:3.0f}%±{ci:2.0f}  dmg_dealt {m('dmg_dealt'):5.0f} taken {m('dmg_taken'):5.0f} atk {m('attack'):4.1f} hits {m('hits'):4.1f}  sec {statistics.median(r['seconds'] for r in rows):3.0f}")
