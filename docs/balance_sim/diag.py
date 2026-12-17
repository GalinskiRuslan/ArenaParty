import glob, json, collections, statistics
rows=collections.defaultdict(list)
for p in glob.glob("C:/Users/Руслан-ПК/AppData/Local/Temp/claude/s/843647179535/scratchpad/sim/results/diag/*.jsonl"):
    for l in open(p,encoding="utf-8"):
        if l.strip():
            r=json.loads(l); rows[r["arena"]].append(r)
H=["bolt","bit","grom","glitch","mira","fox","flask","volt"]
keys={"fight":["dmg_dealt","dmg_taken","attack","ability_used","elim_t"],
 "tiles":["elim_t","ability_used","item_picked","elim_fell"],
 "factory":["resource_delivered","item_picked","ability_used","elim_t"],
 "coins":["ability_used","elim_t","item_picked"],
 "ice":["ability_used","elim_t","item_picked","dmg_taken"]}
for a,r in rows.items():
    print("==",a,len(r),"rounds")
    ks=keys[a]
    print("hero    win%  "+" ".join(f"{k[:12]:>12}" for k in ks))
    for h in H:
        ap=[x for x in r if h in x["heroes"]]
        w=sum(1 for x in ap if x["winner"]==h)
        vals=[]
        for k in ks:
            v=[x["stats"].get(h,{}).get(k,0.0) for x in ap]
            vals.append(statistics.mean(v) if v else 0)
        print(f"{h:7} {100*w/max(len(ap),1):4.0f}  "+" ".join(f"{v:12.1f}" for v in vals), f" n={len(ap)}")
    if a=="fight" or a=="ice" or a=="tiles":
        c=collections.defaultdict(collections.Counter)
        for x in r:
            for h,s in x["stats"].items():
                for k,v in s.items():
                    if k.startswith("elim_") and k!="elim_t": c[h][k]+=v
        for h in H: print(" ",h,dict(c[h]))
