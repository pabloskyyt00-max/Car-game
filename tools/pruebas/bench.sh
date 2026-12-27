#!/bin/bash
SP=/tmp/claude-0/s/934942036064/scratchpad; cd /home/user/vertice
if [ $# = 0 ]; then set -- "solenne_pico kessin_540 brennard_wisp" "hoshiro_sori dunmore_rampart tarvos_seren_gt" "hoshiro_kanna norrland_fjell tarvos_serrano" "brennard_lark hoshiro_tenzan kessin_k90_gt3"; fi
n=0; for g in "$@"; do n=$((n+1)); (timeout 57 godot --headless --fixed-fps 60 res://tests/bench.tscn -- $g > $SP/bench_$n.log 2>&1) & done; wait
for i in $(seq $n); do grep -E "vmáx|MAL|SCRIPT|RESULT" $SP/bench_$i.log; done
python3 -c "
import json,glob,os
p='/home/user/vertice/tools/cars/measured.json'; M=json.load(open(p)) if os.path.exists(p) else {}
for i in range(1,$n+1):
    for l in open('$SP/bench_%d.log'%i):
        if l.startswith('MEDIDA'): M.update(json.loads(l[7:]))
json.dump(M,open(p,'w'),indent=1)"
